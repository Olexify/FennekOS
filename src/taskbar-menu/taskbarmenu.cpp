// Fennek OS: the classic taskbar right-click menu. Search / Show task view / Show the desktop / Task Manager /
// Lock the taskbar / Taskbar settings, instead of Plasma's edit-mode oriented panel menu.
// Selected for panels in the Plasma shell defaults ([Panel][ContainmentActions], see build.sh).
#include <KPluginFactory>
#include <Plasma/Containment>
#include <Plasma/ContainmentActions>
#include <Plasma/Corona>
#include <QAction>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QFile>
#include <QIcon>
#include <QProcess>
#include <QStandardPaths>
#include <libintl.h>

namespace
{
// Fennek's catalog (src/po-fennek): the words in the language you use, English when there's no translation.
QString fennekText(const char *text)
{
    return QString::fromUtf8(dgettext("fennek", text));
}

void kwinShortcut(const QString &name)
{
    auto msg = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/component/kwin"),
                                              QStringLiteral("org.kde.kglobalaccel.Component"), QStringLiteral("invokeShortcut"));
    msg << name;
    QDBusConnection::sessionBus().asyncCall(msg);
}
}

class TaskbarMenu : public Plasma::ContainmentActions
{
    Q_OBJECT
public:
    // Passes the plugin's metadata on: the desktop's Mouse Actions settings page loads a copy of the plugin by its id.
    TaskbarMenu(QObject *parent, const QVariantList &args)
        : Plasma::ContainmentActions(parent, args)
    {
    }

    QList<QAction *> contextualActions() override
    {
        qDeleteAll(m_actions);
        m_actions.clear();
        // The taskbar's own menu only: Plasma puts the clicked applet's entries on top, and keeps showing "Show
        // Alternatives" again by itself, so they're hidden each time, right before the menu opens.
        if (Plasma::Containment *panel = containment()) {
            const auto applets = panel->applets();
            for (Plasma::Applet *applet : applets) {
                if (QAction *alternatives = applet->internalAction(QStringLiteral("alternatives")))
                    alternatives->setVisible(false);
                if (applet->pluginName() == QLatin1String("org.kde.plasma.icontasks"))
                    if (QAction *configure = applet->internalAction(QStringLiteral("configure")))
                        configure->setVisible(false);
            }
        }
        auto add = [this](const char *icon, const QString &text, auto slot) {
            auto *a = new QAction(QIcon::fromTheme(QString::fromLatin1(icon)), text, this);
            connect(a, &QAction::triggered, this, slot);
            m_actions << a;
            return a;
        };
        auto separator = [this] {
            auto *a = new QAction(this);
            a->setSeparator(true);
            m_actions << a;
        };

        add("search", fennekText("Search"), [] {
            QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(QStringLiteral("org.kde.krunner"), QStringLiteral("/App"),
                                                                                   QStringLiteral("org.kde.krunner.App"), QStringLiteral("display")));
        });
        add("view-grid", fennekText("Show task view"), [] { kwinShortcut(QStringLiteral("Overview")); });
        add("fennek-display", fennekText("Show the desktop"), [] { kwinShortcut(QStringLiteral("Show Desktop")); });
        separator();
        add("fennek-activity", fennekText("Task Manager"), [] { QProcess::startDetached(QStringLiteral("fennek-app"), {QStringLiteral("taskmanager")}); });
        separator();

        Plasma::Containment *c = containment();
        Plasma::Corona *corona = c ? c->corona() : nullptr;
        if (corona) {
            auto *lock = add("fennek-lock", fennekText("Lock the taskbar"), [corona](bool locked) {
                corona->setImmutability(locked ? Plasma::Types::UserImmutable : Plasma::Types::Mutable);
            });
            lock->setCheckable(true);
            lock->setChecked(corona->immutability() != Plasma::Types::Mutable);
            lock->setEnabled(corona->immutability() != Plasma::Types::SystemImmutable);

            add("configure", fennekText("Taskbar settings"), [] { QProcess::startDetached(QStringLiteral("fennek-app"), {QStringLiteral("settings"), QStringLiteral("taskbar")}); });

            if (corona->numScreens() > 1) {   // fennek-taskbars
                auto *all = add("view-fullscreen", fennekText("Show taskbar on all displays"), [](bool on) {
                    QProcess::startDetached(QStringLiteral("/usr/libexec/fennek-taskbars"), {on ? QStringLiteral("--all") : QStringLiteral("--one")});
                });
                all->setCheckable(true);
                all->setChecked(!QFile::exists(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/fennek/one-taskbar")));
            }
        }
        return m_actions;
    }

private:
    QList<QAction *> m_actions;
};

K_PLUGIN_CLASS_WITH_JSON(TaskbarMenu, "taskbarmenu.json")

#include "taskbarmenu.moc"
