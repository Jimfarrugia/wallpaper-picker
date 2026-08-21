pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Window

// qmllint disable uncreatable-type
PanelWindow {
    id: window

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: true

    color: Qt.rgba(0, 0, 0, 0.4)

    property string wallpaperDir: Quickshell.env("QS_WALLPAPER_DIR") || ""

    property string thumbnailDir: Quickshell.env("HOME") + "/.cache/wallpaper-picker/thumbs/" + wallpaperDir.split("/").pop()

    property bool loading: true

    Scaler {
        id: scaler
        currentWidth: window.width > 0 ? window.width : Screen.width
    }

    function s(val) {
        return scaler.s(val);
    }
    function anim(ms) {
        return ms;
    }

    readonly property real itemWidth: s(400)
    readonly property real itemHeight: s(420)
    readonly property real borderWidth: s(3)
    readonly property real spacing: s(10)
    readonly property real skewFactor: -0.35

    property bool initialFocusSet: false

    Component.onCompleted: {
        console.log("Wallpaper directory:", wallpaperDir);
        console.log("Thumbnail directory:", thumbnailDir);
    }

    function reloadThumbnails() {
        thumbnailModel.clear();

        manifestFile.reload();
        const text = manifestFile.text();
        const lines = text.split("\n");

        for (let i = 0; i < lines.length; ++i) {
            const fields = lines[i].split("\t");
            if (fields.length < 2)
                continue;
            const thumbFile = fields[0];
            const sourcePath = fields[1];
            if (thumbFile.length === 0 || sourcePath.length === 0)
                continue;
            thumbnailModel.append({
                thumbFile: thumbFile,
                sourcePath: sourcePath
            });
        }

        console.log("Loaded thumbnails:", thumbnailModel.count);
        window.loading = false;
    }

    function wallpaperPathForIndex(index) {
        const item = thumbnailModel.get(index);
        return item ? item.sourcePath : "";
    }

    function applyWallpaper(path) {
        console.log("Applying wallpaper:", path);
        Quickshell.execDetached([Quickshell.env("QS_SET_WALLPAPER_SCRIPT"), path]);
        Qt.quit();
    }

    function moveCurrent(direction) {
        if (view.count === 0)
            return;
        let newIndex = view.currentIndex + direction;
        if (newIndex < 0)
            newIndex = 0;
        if (newIndex >= view.count)
            newIndex = view.count - 1;
        view.currentIndex = newIndex;
    }

    function applyCurrent() {
        if (view.currentIndex >= 0 && view.currentIndex < view.count) {
            applyWallpaper(window.wallpaperPathForIndex(view.currentIndex));
        }
    }

    ListModel {
        id: thumbnailModel
    }

    FileView {
        id: manifestFile

        preload: false

        // Guarantees text() re-reads the manifest from disk even when
        // the path did not change between reads.
        blockAllReads: true

        path: window.thumbnailDir + "/manifest"
    }

    Process {
        id: syncProcess

        command: [Quickshell.env("QS_SYNC_THUMBS_SCRIPT"), window.wallpaperDir]

        running: true

        // qmllint disable signal-handler-parameters
        onExited: function (exitCode) {
            console.log("Thumbnail sync finished with exit code:", exitCode);
            if (exitCode === 0) {
                window.reloadThumbnails();
            } else {
                window.loading = false;
            }
        }
        // qmllint enable signal-handler-parameters
    }

    ListView {
        id: view

        visible: !window.loading

        anchors.fill: parent

        model: thumbnailModel

        clip: false
        focus: true

        currentIndex: 0

        orientation: ListView.Horizontal
        spacing: 0
        cacheBuffer: 2000

        interactive: true

        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width / 2) - ((window.itemWidth * 1.5 + window.spacing) / 2)
        preferredHighlightEnd: (width / 2) + ((window.itemWidth * 1.5 + window.spacing) / 2)

        highlightMoveDuration: window.initialFocusSet ? window.anim(500) : 0

        header: Item {
            width: Math.max(0, (view.width / 2) - ((window.itemWidth * 1.5) / 2))
        }
        footer: Item {
            width: Math.max(0, (view.width / 2) - ((window.itemWidth * 1.5) / 2))
        }

        function initFocus() {
            if (visible && count > 0 && !window.initialFocusSet) {
                currentIndex = 0;
                forceLayout();
                positionViewAtIndex(0, ListView.Center);
                window.initialFocusSet = true;
            }
        }

        onVisibleChanged: initFocus()
        onCountChanged: initFocus()

        delegate: Item {
            id: delegateRoot

            required property string thumbFile
            required property string sourcePath
            required property int index

            readonly property bool isCurrent: ListView.isCurrentItem
            readonly property bool isVisuallyEnlarged: isCurrent

            readonly property real targetWidth: isVisuallyEnlarged ? (window.itemWidth * 1.5) : (window.itemWidth * 0.5)
            readonly property real targetHeight: isVisuallyEnlarged ? (window.itemHeight + window.s(30)) : window.itemHeight

            property real pressScale: 1.0

            readonly property string wallpaperPath: sourcePath
            readonly property string thumbnailSource: "file://" + window.thumbnailDir + "/" + thumbFile

            width: targetWidth + window.spacing
            height: targetHeight
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined

            opacity: isVisuallyEnlarged ? 1.0 : 0.6
            z: isVisuallyEnlarged ? 10 : 1

            Timer {
                id: clickPulseReset
                interval: 120
                onTriggered: delegateRoot.pressScale = 1.0
            }

            Behavior on scale {
                enabled: window.initialFocusSet
                NumberAnimation {
                    duration: window.anim(500)
                    easing.type: Easing.InOutQuad
                }
            }
            Behavior on width {
                enabled: window.initialFocusSet
                NumberAnimation {
                    duration: window.anim(500)
                    easing.type: Easing.InOutQuad
                }
            }
            Behavior on height {
                enabled: window.initialFocusSet
                NumberAnimation {
                    duration: window.anim(500)
                    easing.type: Easing.InOutQuad
                }
            }
            Behavior on opacity {
                enabled: window.initialFocusSet
                NumberAnimation {
                    duration: window.anim(500)
                    easing.type: Easing.InOutQuad
                }
            }

            Item {
                id: frame

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -(window.skewFactor * height / 2)

                width: parent.width > 0 ? parent.width * (delegateRoot.targetWidth / (delegateRoot.targetWidth + window.spacing)) : 0
                height: parent.height
                scale: delegateRoot.pressScale

                Behavior on scale {
                    NumberAnimation {
                        duration: window.anim(180)
                        easing.type: Easing.OutBack
                    }
                }

                transform: Matrix4x4 {
                    property real s: window.skewFactor
                    matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        view.currentIndex = delegateRoot.index;
                        delegateRoot.pressScale = 0.94;
                        clickPulseReset.start();
                        window.applyWallpaper(delegateRoot.wallpaperPath);
                    }
                }

                Image {
                    anchors.fill: parent
                    source: delegateRoot.thumbnailSource
                    sourceSize: Qt.size(1, 1)
                    fillMode: Image.Stretch
                    asynchronous: true
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: window.borderWidth

                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                    }
                    clip: true

                    Image {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: window.s(-50)
                        width: (window.itemWidth * 1.5) + ((window.itemHeight + window.s(30)) * Math.abs(window.skewFactor)) + window.s(50)
                        height: window.itemHeight + window.s(30)
                        fillMode: Image.PreserveAspectCrop
                        source: delegateRoot.thumbnailSource
                        asynchronous: true

                        transform: Matrix4x4 {
                            property real s: -window.skewFactor
                            matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }
                    }
                }
            }
        }

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Q:
            case Qt.Key_Escape:
                Qt.quit();
                event.accepted = true;
                break;
            case Qt.Key_H:
            case Qt.Key_K:
            case Qt.Key_Left:
            case Qt.Key_Up:
                window.moveCurrent(-1);
                event.accepted = true;
                break;
            case Qt.Key_J:
            case Qt.Key_L:
            case Qt.Key_Right:
            case Qt.Key_Down:
                window.moveCurrent(1);
                event.accepted = true;
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                window.applyCurrent();
                event.accepted = true;
                break;
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: event => {
                if (event.angleDelta.y < 0) {
                    window.moveCurrent(1);
                } else if (event.angleDelta.y > 0) {
                    window.moveCurrent(-1);
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent

        visible: window.loading

        color: "transparent"

        Text {
            anchors.centerIn: parent

            text: "Loading Wallpapers..."

            color: "white"
            font.pixelSize: 28
        }
    }
}
