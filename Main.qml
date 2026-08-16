import Quickshell
import QtQuick
import QtQuick.Controls

ShellRoot {
    WallpaperPicker {
    }

    Connections {
        target: Quickshell

        function onLastWindowClosed() {
            Qt.quit()
        }
    }
}
