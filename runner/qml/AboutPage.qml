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
                text: qsTr("Version %1").arg(page.version)
                color: Theme.secondaryHighlightColor
            }

            AboutText {
                text: qsTr("Runs websites as apps: each one gets its own launcher icon, cover and "
                           + "login store, all sharing one sandboxed runner.")
            }
            AboutText {
                text: qsTr("Licence: %1").arg(link("https://polyformproject.org/licenses/noncommercial/1.0.0/",
                                                   "PolyForm Noncommercial 1.0.0"))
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
