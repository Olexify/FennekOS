#!/usr/bin/python3
"""Fennek OS changes to the archive tool (Ark), applied to Fedora's source during the image build (build.sh):

  1. Zip comes first: in Compress (right-click) and as the new-archive dialog's starting type. Everyone can open a zip.
  2. A password zip can use ZipCrypto, which every computer's built-in zip support opens. AES-256 stays the default;
     the warning under the choice says, in plain words, who can open which, and ZipCrypto takes only a plain
     (ASCII) password, because other computers read typed passwords in their own code page.

The new wording is in Fennek's catalog (domain "fennek"). Each change looks for an exact piece of Ark's code; if a new
version changed it, the build stops here with the piece named.

  patch.py ARK_SOURCE_DIR
"""
import pathlib, sys

root = pathlib.Path(sys.argv[1])


def patch(rel, old, new, count=1):
    p = root / rel
    t = p.read_text(encoding="utf-8")
    assert t.count(old) == count, f"{rel}: expected {count} of: {old[:80]!r}"
    p.write_text(t.replace(old, new), encoding="utf-8")


# 1. Zip first.
zip_item = """    const QMimeType zipMime = QMimeDatabase().mimeTypeForName(QStringLiteral("application/zip"));
    // Don't offer zip compression if no zip plugin is available.
    if (!m_pluginManager->preferredWritePluginsFor(zipMime).isEmpty()) {
        compressMenu->addAction(createAction(icon, parentWidget, urlList, QStringLiteral("zip")));
        actionsToBeDisabledInReadOnlyDir << compressMenu->actions().last();
    }
"""
targz_item = """    compressMenu->addAction(createAction(icon, parentWidget, urlList, QStringLiteral("tar.gz")));
    actionsToBeDisabledInReadOnlyDir << compressMenu->actions().last();
"""
patch("app/compressfileitemaction.cpp", targz_item + "\n" + zip_item, zip_item.replace("    const QMimeType", "    // Fennek OS: zip first, everyone can open it.\n    const QMimeType", 1) + "\n" + targz_item)
patch("kerfuffle/createdialog.cpp", 'm_config.readEntry("LastMimeType", QStringLiteral("application/x-compressed-tar"))',
      'm_config.readEntry("LastMimeType", QStringLiteral("application/zip")) /* Fennek OS */')

# 2. ZipCrypto.
patch("plugins/libzipplugin/kerfuffle_libzip.json.cmake", '            "AES128"\n        ],', '            "AES128",\n            "ZipCrypto"\n        ],')
patch("plugins/libzipplugin/libzipplugin.cpp",
      """            zip_file_set_encryption(archive, index, ZIP_EM_AES_256, password().toUtf8().constData());
        }
""", """            zip_file_set_encryption(archive, index, ZIP_EM_AES_256, password().toUtf8().constData());
        } else if (options.encryptionMethod() == QLatin1String("ZipCrypto")) { // Fennek OS
            zip_file_set_encryption(archive, index, ZIP_EM_TRAD_PKWARE, password().toUtf8().constData());
        }
""")
patch("kerfuffle/compressionoptionswidget.cpp", """    // AES encryption is not supported by unzip, warn the users if they are creating a zip.
    warningMsgWidget->setVisible(value != QLatin1String("ZipCrypto") && ArkSettings::showEncryptionWarning());
""", """    // Fennek OS: say who can open which.
    if (value == QLatin1String("ZipCrypto")) {
        warningMsgWidget->setText(i18nd("fennek", "Any computer can open this zip, but ZipCrypto is weak protection: it only keeps casual eyes out."));
    } else {
        warningMsgWidget->setText(i18nd("fennek", "Many computers can't open this zip without an extra tool such as 7-Zip. For a zip anyone can open, choose ZipCrypto."));
    }
    warningMsgWidget->setVisible(ArkSettings::showEncryptionWarning());
""")
patch("kerfuffle/createdialog.cpp", """    switch (m_ui->optionsWidget->passwordStatus()) {
    case KNewPasswordWidget::WeakPassword:
""", """    // Fennek OS: other computers read a typed ZipCrypto password in their own code page; only ASCII is the same everywhere.
    if (encryptionMethod() == QLatin1String("ZipCrypto")) {
        const QString typed = password();
        for (const QChar c : typed) {
            if (c.unicode() < 0x20 || c.unicode() > 0x7e) {
                KMessageBox::error(this, i18nd("fennek", "With ZipCrypto, use only English letters, digits and common symbols in the password, or other computers won't accept it."));
                return;
            }
        }
    }

    switch (m_ui->optionsWidget->passwordStatus()) {
    case KNewPasswordWidget::WeakPassword:
""")
print("ark: Fennek changes applied")
