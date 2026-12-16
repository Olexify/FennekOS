// Fennek OS: the lock screen's clock, large at the bottom left as on the sign-in screen; it makes room for the password.
import QtQuick
import org.kde.plasma.clock as PlasmaClock

Column {
    id: root

    required property bool resting   // nobody is typing a password
    readonly property date now: timeSource.dateTime

    component Line: Text {
        color: "white"
        font.family: "Inter"
        textFormat: Text.PlainText
        opacity: root.resting ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.InOutQuad } }
    }

    Line {
        text: Qt.formatTime(root.now, Qt.locale(), Locale.ShortFormat)
        font.pixelSize: Math.round(root.parent.height * 0.11)
        font.weight: Font.Light
        font.features: ({ "tnum": 1 })
    }
    Line {
        text: root.now.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
        font.pixelSize: Math.round(root.parent.height * 0.035)
    }

    PlasmaClock.Clock {
        id: timeSource
        trackSeconds: Qt.locale().timeFormat(Locale.ShortFormat).includes("s")
    }
}
