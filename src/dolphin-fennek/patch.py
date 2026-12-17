#!/usr/bin/python3
"""Fennek OS changes to Files (Dolphin), applied to Fedora's source during the image build (build.sh):

  1. No separator lines between groups (This PC: Drives / Folders / Frequent folders).
  2. (Groups fold on a click on their name: Dolphin's own since 26.12, so no change here.)
  3. Home is the start page: when the folder shown is your home folder, the view lists the thispc:/ page instead
     (src/thispc: everything in your home as big tiles, the main folders with their own icons, then frequent
     folders and drives). The address stays your home folder; its entries are your real files and folders (rename,
     delete, drag and drop work as anywhere), and the page refreshes when something in your home changes.
  4. Details pop-up only on purpose: resting the pointer on an item you selected (clicked) shows its details (size,
     dates, picture size, length; a folder: how many items) after a moment; passing over items shows nothing.

  5-10. See the numbered comments below (the name Files, big thumbnails, a drive's Safely Remove, search, Hide or Unhide).

Each change looks for an exact piece of Dolphin's code; if a new Dolphin version changed it, the build stops here
with the piece named, instead of shipping a half-patched Files.

  patch.py DOLPHIN_SOURCE_DIR
"""
import pathlib, sys

src = pathlib.Path(sys.argv[1]) / "src" / "kitemviews"


def patch(rel, old, new, count=1):
    p = src / rel
    t = p.read_text(encoding="utf-8")
    assert t.count(old) == count, f"{rel}: expected {count} of: {old[:80]!r}"
    p.write_text(t.replace(old, new), encoding="utf-8")


# 1. No separator lines between groups. (Folding a group by a click on its name is Dolphin's own since 26.12.)
patch("kstandarditemlistgroupheader.cpp",
      "void KStandardItemListGroupHeader::paintSeparator(QPainter *painter, const QColor &color)\n{\n",
      "void KStandardItemListGroupHeader::paintSeparator(QPainter *painter, const QColor &color)\n{\n"
      "    if (painter) {\n        return; // Fennek OS: no separator lines between groups\n    }\n")

# 3. Home shows the Home page (thispc:/), with the same view settings.
views = pathlib.Path(sys.argv[1]) / "src" / "views"


def patch_view(old, new):
    p = views / "dolphinview.cpp"
    t = p.read_text(encoding="utf-8")
    assert t.count(old) == 1, f"views/dolphinview.cpp: expected 1 of: {old[:80]!r}"
    p.write_text(t.replace(old, new), encoding="utf-8")


patch_view("#include <QApplication>\n", """#include <QApplication>
#include <KDirWatch>
#include <QDir>
#include <QSocketNotifier>
#include <QTimer>
#include <fcntl.h>

namespace
{
// Fennek OS: the home folder is shown as the Home page (thispc:/).
bool fennekIsHome(const QUrl &url)
{
    return url.isLocalFile() && QDir(url.toLocalFile()).canonicalPath() == QDir(QDir::homePath()).canonicalPath();
}
const QUrl fennekHomePage(QStringLiteral("thispc:/"));
}
""")
patch_view("""    if (reload) {
        m_model->refreshDirectory(url);
    } else {
        m_model->loadDirectory(url);
    }
}""", """    if (fennekIsHome(url)) { // Fennek OS: the Home page; refreshed when the home folder or the open drives change
        if (!property("fennekWatch").toBool()) {
            setProperty("fennekWatch", true);
            static KDirWatch *watch = nullptr;
            static QSocketNotifier *mounts = nullptr;
            if (!watch) {
                watch = new KDirWatch(qApp);
                watch->addDir(QDir::homePath());
                // The kernel flags this file when something is mounted or unmounted: no idle cost.
                const int fd = ::open("/proc/self/mounts", O_RDONLY | O_CLOEXEC);
                if (fd >= 0) {
                    mounts = new QSocketNotifier(fd, QSocketNotifier::Exception, qApp);
                }
            }
            auto *later = new QTimer(this);
            later->setSingleShot(true);
            later->setInterval(400);
            connect(later, &QTimer::timeout, this, [this] {
                if (fennekIsHome(m_url)) {
                    m_model->refreshDirectory(fennekHomePage);
                }
            });
            connect(watch, &KDirWatch::dirty, later, qOverload<>(&QTimer::start));
            if (mounts) {
                connect(mounts, &QSocketNotifier::activated, later, qOverload<>(&QTimer::start));
            }
            // Free space changes while the window is elsewhere.
            connect(qApp, &QGuiApplication::applicationStateChanged, later, [later](Qt::ApplicationState state) {
                if (state == Qt::ApplicationActive) {
                    later->start();
                }
            });
        }
        m_model->refreshDirectory(fennekHomePage); // also when just arriving: never the remembered drives and free space
        return;
    }
    if (reload) {
        m_model->refreshDirectory(url);
    } else {
        m_model->loadDirectory(url);
    }
}""")
# 4. The details pop-up: only for a selected item the pointer rests on, after a longer pause.
patch_view("""void DolphinView::slotItemHovered(int index)
{
""", """void DolphinView::slotItemHovered(int index)
{
    setProperty("fennekHovered", index); // Fennek OS: the pop-up waits until this item is selected
""")
patch_view("""void DolphinView::showHoveredItem(KItemListContainer *container, const KFileItem &item, int index)
{
    if (GeneralSettings::showToolTips() && !m_dragging) {""", """void DolphinView::showHoveredItem(KItemListContainer *container, const KFileItem &item, int index)
{
    if (GeneralSettings::showToolTips() && !m_dragging && container->controller()->selectionManager()->isSelected(index)) {""")
patch_view("""void DolphinView::slotItemUnhovered(int index)
{
    Q_UNUSED(index)
""", """void DolphinView::slotItemUnhovered(int index)
{
    Q_UNUSED(index)
    setProperty("fennekHovered", -1);
""")
patch_view("""void DolphinView::slotSelectionChanged(const KItemSet &current, const KItemSet &previous)
{
""", """void DolphinView::slotSelectionChanged(const KItemSet &current, const KItemSet &previous)
{
    // Fennek OS: the item under the pointer was just selected (clicked): its details pop-up can come now.
    const int fennekHovered = property("fennekHovered").isValid() ? property("fennekHovered").toInt() : -1;
    if (fennekHovered >= 0 && current.contains(fennekHovered)) {
        QTimer::singleShot(0, this, [this, fennekHovered] {
            if (property("fennekHovered").toInt() == fennekHovered) {
                slotItemHovered(fennekHovered);
            }
        });
    }
""")
tips = pathlib.Path(sys.argv[1]) / "src" / "views" / "tooltips" / "tooltipmanager.cpp"
t = tips.read_text(encoding="utf-8")
old = "    m_showToolTipTimer->setInterval(500);\n"
assert t.count(old) == 1, "tooltipmanager.cpp: the pop-up delay moved"
tips.write_text(t.replace(old, "    m_showToolTipTimer->setInterval(900); // Fennek OS: on purpose, not in passing\n"), encoding="utf-8")
# 6. Pictures and Videos open with big thumbnails, subfolders too, unless a view was saved there or "apply to all folders" was used.
props = views / "viewproperties.cpp"
t = props.read_text(encoding="utf-8")
old = "void ViewProperties::applyOwnDefaultStyle()\n{\n"
assert t.count(old) == 1, "viewproperties.cpp: applyOwnDefaultStyle() moved"
t = t.replace(old, """// Fennek OS: Pictures and Videos (and their subfolders) open with big thumbnails, unless "apply to all folders" was used.
static bool fennekMediaFolder(const QUrl &url)
{
    if (GeneralSettings::self()->globalViewProps() || GeneralSettings::self()->viewPropsTimestamp().isValid() || !url.isLocalFile()) {
        return false;
    }
    const QString path = url.toLocalFile();
    for (const auto where : {QStandardPaths::PicturesLocation, QStandardPaths::MoviesLocation}) {
        const QString folder = QStandardPaths::writableLocation(where); // home itself: that folder is switched off
        if (folder != QDir::homePath() && (path == folder || path.startsWith(folder + QLatin1Char('/')))) {
            return true;
        }
    }
    return false;
}

""" + old)
old = """    case OwnDefaultStyle::None:
        m_changedProps = false;
        break;
    }
    setZoomLevel(-1);
"""
assert t.count(old) == 1, "viewproperties.cpp: the plain default style moved"
t = t.replace(old, """    case OwnDefaultStyle::None:
        if (fennekMediaFolder(m_url)) { // Fennek OS: big thumbnails
            setViewMode(DolphinView::IconsView);
            setPreviewsShown(true);
            setZoomLevel(6); // 96 px, the classic Large icons
            return;
        }
        m_changedProps = false;
        break;
    }
    setZoomLevel(-1);
""")
# Home keeps the Home page's view, whoever asks: the window reads a folder's view mode before the view itself does.
for old, new in [
    ("ViewProperties::ViewProperties(const QUrl &url)\n", """// Fennek OS: the home folder is shown as the Home page (thispc:/), and has its settings.
static QUrl fennekShownAs(const QUrl &url)
{
    const bool home = url.isLocalFile() && QDir(url.toLocalFile()).canonicalPath() == QDir(QDir::homePath()).canonicalPath();
    return home ? QUrl(QStringLiteral("thispc:/")) : url;
}

ViewProperties::ViewProperties(const QUrl &asked)
"""),
    ("    , m_url(url)\n", "    , m_url(fennekShownAs(asked))\n"),
    ("    GeneralSettings *settings = GeneralSettings::self();\n    const bool useGlobalViewProps",
     "    const QUrl &url = m_url;\n    GeneralSettings *settings = GeneralSettings::self();\n    const bool useGlobalViewProps"),
]:
    assert t.count(old) == 1, "viewproperties.cpp: " + old[:60]
    t = t.replace(old, new)
if "#include <QStandardPaths>" not in t:
    t = t.replace("#include <QBuffer>\n", "#include <QBuffer>\n#include <QStandardPaths>\n", 1)
props.write_text(t, encoding="utf-8")

# 5. Its name is Files (window titles "Home — Files", About): the program, built from main.cpp.
main = pathlib.Path(sys.argv[1]) / "src" / "main.cpp"
t = main.read_text(encoding="utf-8")
import re
t, n = re.subn(r'(KAboutData aboutData\(\s*QStringLiteral\("dolphin"\),\s*)i18n\("Dolphin"\)', r'\1QStringLiteral("Files") /* Fennek OS */', t)
assert n == 1, "main.cpp: the program's name moved"
main.write_text(t, encoding="utf-8")
# 7. A drive's tile on the Home page has what its row in the sidebar has: Safely Remove (Unmount for an internal one).
menu = pathlib.Path(sys.argv[1]) / "src" / "dolphincontextmenu.cpp"
t = menu.read_text(encoding="utf-8")
old = "#include <KActionCollection>\n"
assert t.count(old) == 1, "dolphincontextmenu.cpp: the includes moved"
t = t.replace(old, "#include <KFilePlacesModel>\n" + old)
old = """    // Insert 'Open With' entries
    addOpenWithActions();
"""
assert t.count(old) == 1, "dolphincontextmenu.cpp: Open With moved"
menu.write_text(t.replace(old, """    if (m_fileInfo.mimetype() == QLatin1String("inode/x-fennek-drive")) { // Fennek OS
        KFilePlacesModel *places = DolphinPlacesModelSingleton::instance().placesModel();
        const QModelIndex row = places->closestItem(m_fileInfo.targetUrl());
        // The drive's own row: never for the system disk, and what's closest to it must not be offered instead.
        if (m_fileInfo.targetUrl().path() != QLatin1String("/") && places->isDevice(row) && places->url(row).matches(m_fileInfo.targetUrl(), QUrl::StripTrailingSlash)) {
            if (QAction *remove = places->teardownActionForIndex(row)) {
                remove->setParent(this);
                addAction(remove);
                const QPersistentModelIndex kept(row);
                connect(remove, &QAction::triggered, places, [places, kept] {
                    if (kept.isValid()) {
                        places->requestTeardown(kept);
                    }
                });
            }
        }
    }

""" + old), encoding="utf-8")
# 10. Hide or Unhide in the right-click menu, whichever fits, not both (both for a selection that has some of each).
t = menu.read_text(encoding="utf-8")
for old, new in [
    ("#include <KActionCollection>\n", "#include <KActionCollection>\n#include <KDesktopFileAction>\n"),
    ("#include <QAction>\n", "#include <QAction>\n#include <QFile>\n#include <QFileInfo>\n"),
    ("""    m_fileItemActions->addActionsTo(this, KFileItemActions::MenuActionSource::All, additionalActions);
""", """    m_fileItemActions->addActionsTo(this, KFileItemActions::MenuActionSource::All, additionalActions);
    // Fennek OS: the names in the folder's .hidden list decide (/usr/libexec/fennek-hide writes it).
    int fennekLocal = 0;   // a network place or the Home page's "Add a network location" can't be hidden
    int fennekHidden = 0;
    QString fennekFolder;
    QList<QByteArray> fennekList;
    for (const KFileItem &item : std::as_const(m_selectedItems)) {
        if (!item.isLocalFile()) {
            continue;
        }
        ++fennekLocal;
        const QFileInfo info(item.localPath());
        if (fennekFolder != info.path()) {
            fennekFolder = info.path();
            // A folder from elsewhere can hold anything under that name: only a plain file, and only its first 64 KiB.
            const QFileInfo plain(fennekFolder + QLatin1String("/.hidden"));
            QFile list(plain.filePath());
            fennekList = plain.isFile() && !plain.isSymLink() && list.open(QIODevice::ReadOnly) ? list.read(65536).split('\\n') : QList<QByteArray>();
        }
        fennekHidden += fennekList.contains(QFile::encodeName(info.fileName())) ? 1 : 0;
    }
    const auto fennekActions = actions();
    for (QAction *action : fennekActions) {
        const auto service = action->data().value<KDesktopFileAction>();
        if (service.desktopFilePath().endsWith(QLatin1String("/fennek-hide.desktop"))) {
            action->setVisible(service.actionsKey() == QLatin1String("unhide") ? fennekHidden > 0 : fennekHidden < fennekLocal);
        }
    }
"""),
]:
    assert t.count(old) == 1, "dolphincontextmenu.cpp: " + old[:60]
    t = t.replace(old, new)
menu.write_text(t, encoding="utf-8")
# 8. Searching for a file's name takes plain words: any order, brackets are just brackets, *.pdf means what it always has.
query = pathlib.Path(sys.argv[1]) / "src" / "search" / "dolphinquery.cpp"
t = query.read_text(encoding="utf-8")
for old, new in [
    ("""    qUrlQuery.addQueryItem(QStringLiteral("search"), QUrl::toPercentEncoding(m_searchTerm));
""", """    // Fennek OS: the box keeps what was typed (fennekTerm), the search gets the pattern.
    const bool fennekName = m_searchThrough != SearchThrough::FileContents;
    if (fennekName && (m_searchTerm.contains(QLatin1Char('*')) || m_searchTerm.contains(QLatin1Char('?')))) {
        qUrlQuery.addQueryItem(QStringLiteral("search"), QUrl::toPercentEncoding(QRegularExpression::wildcardToRegularExpression(m_searchTerm)));
        qUrlQuery.addQueryItem(QStringLiteral("fennekTerm"), QUrl::toPercentEncoding(m_searchTerm));
    } else {
        qUrlQuery.addQueryItem(QStringLiteral("search"), QUrl::toPercentEncoding(m_searchTerm));
        if (fennekName) {
            qUrlQuery.addQueryItem(QStringLiteral("syntax"), QStringLiteral("wordlist"));
        }
    }
"""),
    ("""        m_searchTerm = query.queryItemValue(QStringLiteral("search"), QUrl::FullyDecoded);
""", """        m_searchTerm = query.queryItemValue(query.hasQueryItem(QStringLiteral("fennekTerm")) ? QStringLiteral("fennekTerm") : QStringLiteral("search"), QUrl::FullyDecoded);
"""),
]:
    assert t.count(old) == 1, "dolphinquery.cpp: " + old[:60]
    t = t.replace(old, new)
query.write_text(t, encoding="utf-8")
# 9. Everywhere opens the instant index, not a walk through every folder from the root. And no choice of a search tool that isn't on.
bar = pathlib.Path(sys.argv[1]) / "src" / "search" / "bar.cpp"
t = bar.read_text(encoding="utf-8")
for old, new in [
    ("#include <QToolButton>\n", "#include <QProcess>\n#include <QToolButton>\n"),
    ("""    connect(m_everywhereButton, &QToolButton::clicked, this, [this]() {
        if (m_searchConfiguration->searchLocations() == SearchLocations::Everywhere) {
""", """    connect(m_everywhereButton, &QToolButton::clicked, this, [this]() {
        m_everywhereButton->setChecked(false); // Fennek OS: its own window, with the same words
        QProcess::startDetached(QStringLiteral("fennek-app"), {QStringLiteral("search"), m_searchTermEditor->text()});
        return;
        if (m_searchConfiguration->searchLocations() == SearchLocations::Everywhere) {
"""),
]:
    assert t.count(old) == 1, "bar.cpp: " + old[:60]
    t = t.replace(old, new)
bar.write_text(t, encoding="utf-8")
popup = pathlib.Path(sys.argv[1]) / "src" / "search" / "popup.cpp"
t = popup.read_text(encoding="utf-8")
for old, new in [
    ("#include <QToolButton>\n", "#include <Baloo/IndexerConfig>\n#include <QToolButton>\n"),
    ("""    m_filenamesearchContextualHelpButton->setVisible(dolphinQuery->searchThrough() == SearchThrough::FileContents);
""", """    m_filenamesearchContextualHelpButton->setVisible(dolphinQuery->searchThrough() == SearchThrough::FileContents && Baloo::IndexerConfig().fileIndexingEnabled());
"""),
    ("""    searchUsingButtonGroup->addButton(m_balooRadioButton);
""", """    searchUsingButtonGroup->addButton(m_balooRadioButton);
    if (!Baloo::IndexerConfig().fileIndexingEnabled()) { // Fennek OS: with the indexer off there's nothing to choose
        for (QWidget *row : {static_cast<QWidget *>(searchUsingLabel), static_cast<QWidget *>(m_filenamesearchRadioButton),
                             static_cast<QWidget *>(m_filenamesearchContextualHelpButton), static_cast<QWidget *>(m_balooRadioButton),
                             static_cast<QWidget *>(m_balooContextualHelpButton), static_cast<QWidget *>(balooSettingsButton)}) {
            row->hide();
        }
    }
"""),
]:
    assert t.count(old) == 1, "popup.cpp: " + old[:60]
    t = t.replace(old, new)
popup.write_text(t, encoding="utf-8")
# A drive's name is two lines on the Home page ("Local Disk", then its free space); the status bar has one,
# and no room for the "(Points to /run/media/...)" KDE adds.
patch("../statusbar/dolphinstatusbar.cpp",
      "m_label->setText(m_hoveredItemText.isEmpty() ? m_defaultText : m_hoveredItemText);",
      """{
        QString text = m_hoveredItemText.isEmpty() ? m_defaultText : m_hoveredItemText;
        if (const auto line = text.indexOf(QChar(0x2028)); line >= 0) {
            if (const auto path = text.indexOf(QLatin1String(" ("), line); path >= 0)
                text.truncate(path);
            text.replace(line, 1, QStringLiteral(", "));
        }
        m_label->setText(text);
    }""")
# First window: room for four columns of big tiles beside the Information panel. Still fits a 1280x720 screen with the taskbar.
patch("../dolphinmainwindow.cpp", "expandedTo(QSize(760, 550))", "expandedTo(QSize(1060, 640)) /* Fennek OS */")
# The menu's line icons, not the coloured tiles of the terminal and the disk usage app.
patch("../dolphinmainwindow.cpp", 'terminalService ? terminalService->icon() : QLatin1String("utilities-terminal")', 'QStringLiteral("fennek-terminal")')
patch("../dolphinmainwindow.cpp", 'QStringLiteral("filelight")', 'QLatin1String("fennek-diskusage")')
patch("../views/dolphinviewactionhandler.cpp", "    auto trashAction = KStandardAction::moveToTrash(this, &DolphinViewActionHandler::slotTrashActivated, m_actionCollection);\n",
      "    auto trashAction = KStandardAction::moveToTrash(this, &DolphinViewActionHandler::slotTrashActivated, m_actionCollection);\n"
      "    trashAction->setIcon(QIcon::fromTheme(QStringLiteral(\"edit-delete\")));\n"
      "    trashAction->setText(i18nd(\"fennek\", \"Move to Recycle Bin\")); /* Fennek OS: the classic name */\n")
print("dolphin: Fennek changes applied")
