// Login screen that matches hyprlock. Colours and picture come from theme.conf.user, written by wallust
import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    width: 2560; height: 1600
    color: config.base
    readonly property real u: height / 1000      // same proportions at any screen size
    property int session: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string message: ""

    function login() { root.message = ""; sddm.login(user.text, password.text, root.session) }
    function sessionName(i) { var n = sessionModel.data(sessionModel.index(i, 0), Qt.UserRole + 4); return n ? n : "Session" }

    Connections {
        target: sddm
        function onLoginFailed() { root.message = "Wrong password. Try again."; password.text = ""; password.forceActiveFocus(); shake.start() }
    }

    Image { id: wall; anchors.fill: parent; source: config.background; fillMode: Image.PreserveAspectCrop; sourceSize.width: 2560; visible: false }
    MultiEffect { anchors.fill: wall; source: wall; visible: wall.status === Image.Ready; blurEnabled: true; blur: 1; blurMax: 48; autoPaddingEnabled: false }
    Rectangle { anchors.fill: parent; color: config.base; opacity: 0.4 }

    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { var d = new Date(); clock.text = Qt.formatTime(d, "hh:mm ap").slice(0, 5); day.text = Qt.formatDate(d, "dddd, d MMMM") } }

    Text { id: clock; anchors.horizontalCenter: parent.horizontalCenter; y: root.height / 2 - 235 * root.u; color: config.accent; font { family: "Inter"; weight: Font.ExtraBold; pixelSize: 120 * root.u } }
    Text { id: day; anchors { horizontalCenter: parent.horizontalCenter; top: clock.bottom }  color: config.text; font { family: "Inter"; pixelSize: 24 * root.u } }

    Column {
        id: form
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height / 2 + 5 * root.u
        spacing: 12 * root.u

        TextInput {
            id: user
            width: 300 * root.u; horizontalAlignment: TextInput.AlignHCenter
            text: userModel.lastUser; color: config.second; font { family: "Inter"; weight: Font.DemiBold; pixelSize: 20 * root.u }
            selectByMouse: true; KeyNavigation.tab: password; onAccepted: password.forceActiveFocus()
            Text { anchors.centerIn: parent; visible: !user.text && !user.activeFocus; text: "Username"; color: config.text; opacity: 0.5; font: user.font }
        }
        Rectangle {
            width: 300 * root.u; height: 50 * root.u; radius: height / 2
            color: config.base; border { width: Math.max(1, 2 * root.u); color: root.message ? "#ed8796" : (password.activeFocus ? config.accent : config.line) }
            TextInput {
                id: password
                anchors { fill: parent; leftMargin: 22 * root.u; rightMargin: 22 * root.u }
                horizontalAlignment: TextInput.AlignHCenter; verticalAlignment: TextInput.AlignVCenter; clip: true
                echoMode: TextInput.Password; passwordCharacter: "●"; color: config.text; font { family: "Inter"; pixelSize: 16 * root.u }
                KeyNavigation.tab: user; onAccepted: root.login()
                Text { anchors.centerIn: parent; visible: !password.text; text: "Password"; color: config.text; opacity: 0.5; font: password.font }
            }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.message || (keyboard.capsLock ? "Caps Lock is on" : " "); color: "#ed8796"; font { family: "Inter"; pixelSize: 15 * root.u } }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: 12 * root.u; duration: 50 }
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: -12 * root.u; duration: 80 }
            NumberAnimation { target: form; property: "anchors.horizontalCenterOffset"; to: 0; duration: 50 }
        }
    }

    component Pill: Rectangle {
        property alias label: t.text
        signal pressed()
        width: t.implicitWidth + 32 * root.u; height: 40 * root.u; radius: 12 * root.u
        color: Qt.alpha(config.base, 0.75); border { width: 1; color: m.containsMouse ? config.accent : config.line }
        Text { id: t; anchors.centerIn: parent; color: m.containsMouse ? config.accent : config.second; font { family: "Inter"; weight: Font.DemiBold; pixelSize: 15 * root.u } }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: parent.pressed() }
    }
    Pill { anchors { left: parent.left; bottom: parent.bottom; margins: 24 * root.u }  label: root.sessionName(root.session); onPressed: root.session = (root.session + 1) % sessionModel.rowCount() }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 * root.u }
        spacing: 10 * root.u
        Pill { label: "Sleep"; onPressed: sddm.suspend() }
        Pill { label: "Restart"; onPressed: sddm.reboot() }
        Pill { label: "Shut down"; onPressed: sddm.powerOff() }
    }
    Component.onCompleted: user.text ? password.forceActiveFocus() : user.forceActiveFocus()
}
