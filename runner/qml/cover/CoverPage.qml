// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0

CoverBackground {
    Image {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -Theme.paddingLarge * 2
        source: appWindow.wrapperId
                ? "file://" + appWindow.wrapperFile(appWindow.wrapperId, "png")
                : "/usr/share/harbour-wrapperrunner/icons/128x128/harbour-wrapperrunner.png"
        width: Theme.iconSizeLarge; height: width
        sourceSize { width: width; height: height }
    }
    Label {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.itemSizeLarge }
        width: parent.width - 2 * Theme.paddingMedium
        horizontalAlignment: Text.AlignHCenter
        text: appWindow.cfg ? appWindow.cfg.title : qsTr("Web wrappers")
        font.pixelSize: Theme.fontSizeMedium
        truncationMode: TruncationMode.Fade
    }
    CoverActionList {
        enabled: appWindow.webPage !== null
        CoverAction {
            iconSource: "image://theme/icon-cover-refresh"
            onTriggered: if (appWindow.webPage) appWindow.webPage.reload()
        }
        CoverAction {
            iconSource: "image://theme/icon-cover-next"
            onTriggered: if (appWindow.webPage) appWindow.webPage.goHome()
        }
    }
}
