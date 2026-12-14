// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.6
import Sailfish.Silica 1.0

// Wrapped rich text with working links, for the About page.
Label {
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * Theme.horizontalPageMargin
    wrapMode: Text.Wrap
    textFormat: Text.StyledText
    font.pixelSize: Theme.fontSizeSmall
    color: Theme.highlightColor
    linkColor: Theme.primaryColor
    onLinkActivated: Qt.openUrlExternally(link)
}
