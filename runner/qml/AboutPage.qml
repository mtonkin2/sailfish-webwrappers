// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page

    readonly property string version: "@VERSION@"      // filled in by the RPM build
    readonly property string iconDir: "/usr/share/harbour-wrapperrunner/icons"

    function link(url, text) {
        return "<a href=\"" + url + "\">" + (text || url) + "</a>"
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: qsTr("About") }

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.itemSizeHuge * 1.4
                height: width
                sourceSize { width: 256; height: 256 }
                source: iconDir + "/256x256/harbour-wrapperrunner.png"
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Web wrappers")
                font.pixelSize: Theme.fontSizeExtraLarge
                color: Theme.highlightColor
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Version %1").arg(page.version.replace("~", " "))
                color: Theme.secondaryHighlightColor
            }

            AboutText {
                text: qsTr("Runs websites as apps: each one gets its own launcher icon, cover and "
                           + "login store, all sharing one sandboxed runner.")
            }
            AboutText {
                text: qsTr("AI-generated: vibe-coded with %1, Anthropic's AI assistant. "
                           + "Prompting by <b>Michael Tonkin</b>.")
                      .arg(link("https://www.anthropic.com/claude", "Claude"))
            }
            AboutText {
                text: qsTr("Public domain: %1 (text in %2). Free for any use.")
                      .arg(link("https://unlicense.org", "The Unlicense"))
                      .arg("/usr/share/harbour-wrapperrunner/LICENSE")
            }

            AboutText {
                text: qsTr("Source code, releases and bug reports: %1")
                      .arg(link("https://github.com/mtonkin2/sailfish-webwrappers", "github.com/mtonkin2/sailfish-webwrappers"))
            }

            SectionHeader { text: qsTr("Privacy") }
            AboutText {
                text: qsTr("Web wrappers has no accounts, online storage, analytics or trackers: "
                           + "everything it keeps stays on your phone. It only connects to the "
                           + "sites you add, to fetch their name and icon and to show them.")
            }
            AboutText {
                text: qsTr("The sites you add are ordinary websites. They may store data online, "
                           + "set cookies and use trackers of their own, just as in a browser.")
            }

            SectionHeader { text: qsTr("Disclaimer") }
            AboutText {
                text: qsTr("The sites you add are not part of this app, and we are not responsible "
                           + "for their content or behaviour. Site names and icons belong to their "
                           + "owners. Web wrappers is provided as is, without warranty of any kind.")
            }

            SectionHeader { text: qsTr("Icon") }
            AboutText {
                text: qsTr("The globe in the app icon is from the Nuvola icon theme by "
                           + "<b>David Vignoni</b>, used under the GNU LGPL 2.1 (%1). "
                           + "Its source and the licence text are installed in %2.")
                      .arg(link("https://commons.wikimedia.org/wiki/File:Nuvola_apps_browser.svg", "source"))
                      .arg(iconDir)
            }

            SectionHeader { text: qsTr("Built on") }
            Repeater {
                model: [
                    { name: "Sailfish OS & Silica", by: "Jolla", lic: "", url: "https://sailfishos.org" },
                    { name: "Sailfish WebView / Gecko", by: "Jolla, Mozilla", lic: "MPL 2.0",
                      url: "https://github.com/sailfishos/sailfish-components-webview" },
                    { name: "Qt 5 & QML", by: "The Qt Company", lic: "LGPL", url: "https://www.qt.io" },
                    { name: "libsailfishapp (sailfish-qml)", by: "Jolla", lic: "LGPL 2.1",
                      url: "https://github.com/sailfishos/libsailfishapp" },
                    { name: "Sailjail & Firejail", by: "Jolla, Firejail authors", lic: "BSD, GPL 2",
                      url: "https://github.com/sailfishos/sailjail" },
                    { name: "Python 3 (webwrapper-home)", by: "Python Software Foundation", lic: "PSF",
                      url: "https://www.python.org" }
                ]
                delegate: AboutText {
                    text: "<b>" + link(modelData.url, modelData.name) + "</b><br/>"
                          + modelData.by + (modelData.lic ? " · " + modelData.lic : "")
                }
            }
        }
    }
}
