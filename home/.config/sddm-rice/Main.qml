// Shows one qylock theme, picked at random each time the login screen appears
import QtQuick

Item {
    id: picker
    width: 2560; height: 1600
    readonly property var themes: ["pixel-sakura", "forest", "last-of-us", "man-bicycle"]
    readonly property string pick: config.only || themes[Math.floor(Math.random() * themes.length)]

    Rectangle { anchors.fill: parent; color: "black" }
    Loader {
        id: loader
        anchors.fill: parent
        focus: true
        source: "qylock/" + picker.pick + "/Main.qml"
        onStatusChanged: {
            if (status === Loader.Ready) console.log("login theme:", source)
            else if (status === Loader.Error && source != Qt.resolvedUrl("Fallback.qml")) source = "Fallback.qml"
        }
    }
}
