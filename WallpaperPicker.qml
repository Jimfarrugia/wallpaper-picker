import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import Qt.labs.folderlistmodel

FloatingWindow {
    id: window

    title: "Wallpaper Picker"

    implicitWidth: 1200
    implicitHeight: 800

    color: "#111111"

    property string wallpaperDir: Quickshell.env("QS_WALLPAPER_DIR") || ""

    property string thumbnailDir: Quickshell.env("HOME") +
        "/.cache/wallpaper-picker/thumbs/" +
        wallpaperDir.split("/").pop()

    property bool loading: true

    Component.onCompleted: {
        console.log("Wallpaper directory:", wallpaperDir)
        console.log("Thumbnail directory:", thumbnailDir)
    }

    Process {
        id: syncProcess

        command: [
            Quickshell.env("QS_SYNC_THUMBS_SCRIPT"),
            window.wallpaperDir
        ]

        running: true

        onExited: exitCode => {
            console.log("Thumbnail sync finished with exit code:", exitCode)
            if (exitCode === 0) {
                thumbnailModel.folder = ""
                thumbnailModel.folder = "file://" + window.thumbnailDir
            }
            window.loading = false
        }

    }

    FolderListModel {
        id: thumbnailModel

        folder: "file://" + window.thumbnailDir

        nameFilters: [
            "*.jpg"
        ]

        showDirs: false
        showFiles: true
    }

    GridView {
        id: grid

        visible: !window.loading

        anchors {
            fill: parent
            margins: 5
        }

        model: thumbnailModel

        clip: true
        focus: true

        currentIndex: 0

        cellWidth: width / 3
        cellHeight: cellWidth * 9 / 16

        keyNavigationWraps: true

        delegate: Item {
            id: delegateRoot

            width: grid.cellWidth
            height: grid.cellHeight

            property bool selected: index === grid.currentIndex

            property string thumbnailName: fileName
            property string wallpaperName: thumbnailName.replace(/\.jpg$/i, "")
            property string wallpaperPath:
                window.wallpaperDir + "/" + wallpaperName

            Rectangle {
                anchors.fill: parent
                anchors.margins: 5

                color: "transparent"

                Image {
                    anchors.fill: parent

                    source: "file://" +
                        window.thumbnailDir + "/" +
                        delegateRoot.thumbnailName

                    fillMode: Image.PreserveAspectCrop

                    asynchronous: true
                    cache: true
                    smooth: true
                }

                Rectangle {
                    anchors.fill: parent

                    color: "transparent"

                    border.width: delegateRoot.selected ? 4 : 0
                    border.color: "white"
                }

                MouseArea {
                    anchors.fill: parent

                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        grid.currentIndex = index

                        console.log(
                            "Applying wallpaper:",
                            delegateRoot.wallpaperPath
                        )

                        Quickshell.execDetached([
                            Quickshell.env("QS_SET_WALLPAPER_SCRIPT"), 
                            delegateRoot.wallpaperPath
                        ])

                        Qt.quit()
                    }
                }
            }
        }

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Q:
            case Qt.Key_Escape:
                Qt.quit()
                event.accepted = true
                break

            case Qt.Key_H:
            case Qt.Key_Left:
                grid.moveCurrentIndexLeft()
                event.accepted = true
                break

            case Qt.Key_L:
            case Qt.Key_Right:
                grid.moveCurrentIndexRight()
                event.accepted = true
                break

            case Qt.Key_K:
            case Qt.Key_Up:
                grid.moveCurrentIndexUp()
                event.accepted = true
                break

            case Qt.Key_J:
            case Qt.Key_Down:
                grid.moveCurrentIndexDown()
                event.accepted = true
                break

            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (grid.currentItem) {
                    console.log(
                        "Applying wallpaper:",
                        grid.currentItem.wallpaperPath
                    )

                    Quickshell.execDetached([
                        Quickshell.env("QS_SET_WALLPAPER_SCRIPT"), 
                        grid.currentItem.wallpaperPath
                    ])

                    Qt.quit()
                }

                event.accepted = true
                break
            }
        }
    }

    Rectangle {
        anchors.fill: parent

        visible: window.loading

        color: "#111111"

        Text {
            anchors.centerIn: parent

            text: "Loading Wallpapers..."

            color: "white"
            font.pixelSize: 28
        }
    }
}
