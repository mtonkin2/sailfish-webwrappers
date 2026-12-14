// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0
import Qt.labs.folderlistmodel 2.1
import "wrapper.js" as W

// Started with an id: loads that wrapper (or shows why it can't).
// Started without one (the runner's own launcher icon): lists the wrappers, adds new ones from a
// URL, removes them. Wrappers open from their own launcher icons: opening one in this process too
// could run two copies of it on one browser profile.
Page {
    id: page
    allowedOrientations: Orientation.All

    property string startId: appWindow.argId()
    property string error: ""

    // Test hooks: harbour-wrapperrunner --add URL [--dump DIR]
    function argAfter(flag) {
        var a = Qt.application.arguments
        for (var i = 0; i < a.length - 1; i++) if (a[i] === flag) return a[i + 1]
        return ""
    }

    Component.onCompleted: {
        if (startId) appWindow.openWrapper(startId, function (e) { page.error = e })
        else if (argAfter("--add")) addTimer.start()
    }
    Timer {
        id: addTimer
        interval: 1
        onTriggered: pageStack.push(Qt.resolvedUrl("AddPage.qml"),
                                    { initialUrl: page.argAfter("--add"), dumpDir: page.argAfter("--dump"),
                                      autoAccept: Qt.application.arguments.indexOf("--accept") >= 0 })
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        visible: page.startId === "" || page.error !== ""
        model: page.startId ? null : folders

        PullDownMenu {
            visible: page.startId === ""
            MenuItem {
                text: qsTr("About")
                onClicked: pageStack.push(Qt.resolvedUrl("AboutPage.qml"))
            }
            MenuItem {
                text: qsTr("Add from URL")
                onClicked: { appWindow.message = ""; pageStack.push(Qt.resolvedUrl("AddPage.qml")) }
            }
        }

        header: Column {
            width: list.width
            PageHeader {
                title: page.startId ? page.startId : qsTr("Web wrappers")
                description: page.startId ? "" : qsTr("Open them from the app grid")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text !== ""
                text: appWindow.message
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                onTextChanged: if (text) console.log("[runner] message:", text)
            }
            Item { width: 1; height: appWindow.message ? Theme.paddingLarge : 0 }
        }

        delegate: ListItem {
            id: item
            property string wid: fileName.replace(/\.json$/, "")
            property string title: wid
            property string url: ""
            property bool empty: false        // removed from the GUI (emptied files)
            property bool removed: false
            visible: !empty && !removed && W.validId(wid)
            contentHeight: visible ? Theme.itemSizeMedium : 0
            Component.onCompleted: W.readRaw(filePath, function (text) {
                if (text.trim() === "") { item.empty = true; return }
                var r
                try { r = W.resolve(JSON.parse(text), item.wid) } catch (e) { r = { error: String(e) } }
                if (r.cfg) { item.title = r.cfg.title; item.url = r.cfg.url }
                else item.url = r.error
            })
            Image {
                id: icon
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.iconSizeMedium; height: width
                source: item.visible ? "file://" + appWindow.wrapperFile(item.wid, "png") : ""
                sourceSize { width: width; height: height }
                cache: false
            }
            Column {
                anchors {
                    left: icon.right; leftMargin: Theme.paddingLarge
                    right: parent.right; rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
                Label { width: parent.width; text: item.title; truncationMode: TruncationMode.Fade }
                Label {
                    width: parent.width; text: item.url; truncationMode: TruncationMode.Fade
                    font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryColor
                }
            }
            menu: ContextMenu {
                MenuItem {
                    text: qsTr("Remove")
                    onClicked: item.remorseDelete(function () {
                        appWindow.removeWrapper(item.wid)
                        item.removed = true
                        appWindow.message = qsTr("Removed %1. Its logins are kept until you run: webwrapper-home remove %2 --purge")
                                .arg(item.title).arg(item.wid)
                    })
                }
            }
            onClicked: openMenu()
        }

        ViewPlaceholder {
            enabled: !page.startId && folders.count === 0 && !page.error
            text: qsTr("No web wrappers yet")
            hintText: qsTr("Pull down to add one from a web address")
        }
        VerticalScrollDecorator {}
    }

    // Error banner (bad config, missing wrapper, ...)
    Label {
        visible: page.error !== ""
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.horizontalPageMargin }
        wrapMode: Text.Wrap
        color: Theme.errorColor
        text: page.error
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.startId !== "" && page.error === ""
    }

    FolderListModel {
        id: folders
        folder: "file://" + appWindow.wrappersDir
        nameFilters: ["*.json"]
        showDirs: false
        showDotAndDotDot: false
        sortField: FolderListModel.Name
    }
}
