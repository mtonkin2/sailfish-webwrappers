// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0
import "wrapper.js" as W

// Shared runner for web wrappers kept in the user's home:
//   sailfish-qml harbour-wrapperrunner <id>
// loads ~/.local/share/harbour-wrapperrunner/wrappers/<id>.json. Without an id it lists the
// wrappers and can add new ones from a URL (AddPage.qml).
//
// Each wrapper gets its own WebView profile (cookies, logins, cache): before the web engine
// starts, the application name becomes "harbour-wrapperrunner/<id>", so the engine's profile
// goes to ~/.cache/harbour-wrapperrunner/harbour-wrapperrunner/<id>/.mozilla, inside the
// runner's sandbox. This file must not import Sailfish.WebView: importing it starts the engine.
ApplicationWindow {
    id: appWindow

    readonly property string appName: "harbour-wrapperrunner"
    readonly property string wrappersDir: StandardPaths.genericData + "/" + appName + "/wrappers"

    property string wrapperId: ""
    property var cfg: null
    property string homeUrl: cfg ? cfg.url : ""
    property string pageTitle: cfg ? cfg.title : qsTr("Web wrappers")
    property Item webPage
    property bool engineStarted: false

    property string message: ""          // shown on the start page

    function wrapperFile(id, ext) { return wrappersDir + "/" + id + "." + ext }

    // Write a new wrapper's config, then its launcher entry (icon already saved). Lives here, not
    // in AddPage, because the page is gone by the time the writes finish.
    function saveWrapper(jsonPath, json, desktopPath, entry, title) {
        W.writeFile(jsonPath, json, function (ok) {
            if (!ok) { message = qsTr("Could not write %1").arg(jsonPath); return }
            W.writeFile(desktopPath, entry, function (ok2) {
                message = ok2 ? qsTr("Added %1: it is in the app grid").arg(title)
                              : qsTr("Could not write the launcher entry %1").arg(desktopPath)
            })
        })
    }

    // "Remove" from the GUI: QML can't delete files, so empty them. The launcher drops an empty
    // entry; webwrapper-home deletes empty files. Logins stay (webwrapper-home remove --purge).
    function removeWrapper(id) {
        var desktop = StandardPaths.genericData + "/applications/" + W.RUNNER + "-" + id + ".desktop"
        W.writeFile(desktop, "", function () {
            W.writeFile(wrapperFile(id, "json"), "", function () {
                W.writeFile(wrapperFile(id, "png"), "", function () {})
            })
        })
    }

    // Wrapper id from the command line: the argument after the app name, written
    // "harbour-wrapperrunner-<id>" by webwrapper-home (a token only that wrapper's window has, so
    // lipstick matches windows to the right launcher icon) or plain "<id>".
    function argId() {
        var a = Qt.application.arguments
        for (var i = 0; i < a.length - 1; i++) {
            if (a[i] !== appName) continue
            var id = a[i + 1]
            if (id.indexOf(appName + "-") === 0) id = id.slice(appName.length + 1)
            return W.validId(id) ? id : ""
        }
        return ""
    }

    // Load and show wrapper <id>. Only once per process: the engine profile can't change later.
    function openWrapper(id, onError) {
        if (engineStarted) { onError(qsTr("Close this app first, then open the other wrapper")); return }
        W.loadConfig(wrapperFile(id, "json"), id, function (r) {
            if (r.error) { console.warn("[runner]", r.error); onError(r.error); return }
            engineStarted = true
            wrapperId = id
            cfg = r.cfg
            Qt.application.name = appName + "/" + id
            console.log("[runner] wrapper", id, "profile name", Qt.application.name)
            pageStack.replace(Qt.resolvedUrl("pages/WebPage.qml"), {}, PageStackAction.Immediate)
        })
    }

    initialPage: Component { StartPage {} }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations
    _defaultPageOrientations: Orientation.All
}
