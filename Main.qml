import Quickshell
import QtQuick

ShellRoot {
    WallpaperPicker {}

    Connections {
        target: Quickshell

        function onLastWindowClosed() {
            Qt.quit();
        }
    }
}
