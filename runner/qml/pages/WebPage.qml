// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.WebView 1.0
import Sailfish.WebEngine 1.0

// The make-wrapper.js WebViewPage, driven by appWindow.cfg (see wrapper.js) instead of
// generated code. Loaded only after the application name is set (see harbour-wrapperrunner.qml).
WebViewPage {
    id: page
    allowedOrientations: Orientation.All

    readonly property var cfg: appWindow.cfg

    function isInternal(u) {
        var m = String(u).match(/^[a-z]+:\/\/([^\/:?#]+)/i)
        if (!m) return true            // about:, data:, blob: etc.
        var host = m[1].toLowerCase()
        for (var i = 0; i < cfg.domains.length; i++) {
            var d = cfg.domains[i]
            if (host === d || host.slice(-(d.length + 1)) === "." + d) return true
        }
        return false
    }
    // The engine's default pixel ratio, same rule as sailfish-components-webview
    // (lib/webenginesettings.cpp). WebEngineSettings.pixelRatio can't be read for this:
    // it is saved in the profile (layout.css.devPixelsPerPx) and is not loaded yet here.
    function defaultPixelRatio() {
        var whole = function(r) { return (Screen.width / r) % 1 === 0 && (Screen.height / r) % 1 === 0 }
        var r = Math.round(1.5 * Theme.pixelRatio / 0.5) * 0.5
        if (r >= 2.0 && !whole(r)) { if (whole(Math.floor(r))) r = Math.floor(r) }
        else if (Screen.width >= 1080) r = Math.round(r)
        return r
    }
    // Plain links and redirects in the same window: a page outside the domains opens in the
    // browser, and the app goes back to where it was. Loop guard: the same outside URL again
    // within 5 s means the page we went back to sends us out again; then step back past it,
    // or stop at the start page.
    property string lastExternal: ""
    property real lastExternalAt: 0
    property int externalRepeats: 0
    property bool skipBack: false
    function routeUrl(u) {
        if (isInternal(u)) {
            if (page.skipBack) {
                page.skipBack = false
                if (webView.canGoBack) webView.goBack()
            }
            return
        }
        webView.stop()
        var s = String(u), now = Date.now()
        var again = s === page.lastExternal && now - page.lastExternalAt < 5000
        page.lastExternal = s
        page.lastExternalAt = now
        page.externalRepeats = again ? page.externalRepeats + 1 : 0
        if (!again) {
            console.log("[wrapper] external, opening in the browser:", s)
            Qt.openUrlExternally(u)
            if (webView.canGoBack) webView.goBack()
            else webView.load(appWindow.homeUrl, false)
        } else if (webView.canGoBack && page.externalRepeats <= 2) {
            console.log("[wrapper] redirected out again, going back past it:", s)
            page.skipBack = true
            webView.goBack()
        } else {
            console.log("[wrapper] redirect loop to", s, "- if it is the start page, add its domain to domains")
        }
    }
    function goHome() { webView.load(appWindow.homeUrl, false) }
    function reload() { webView.reload() }
    function matchesHomeAfter(u) {
        for (var i = 0; i < cfg.homeAfter.length; i++) if (cfg.homeAfter[i].test(String(u))) return true
        return false
    }

    // keepalive: while in the background, reload every N minutes so the site's idle logout
    // timer restarts.
    Timer {
        interval: Math.max(1, cfg.keepalive) * 60 * 1000
        repeat: true
        running: cfg.keepalive > 0 && Qt.application.state !== Qt.ApplicationActive
        onTriggered: { console.log("[wrapper] keep-alive reload"); webView.reload() }
    }

    // homeAfter: a page that expects to run in a popup (e.g. an OAuth return page) ends up in the
    // main view. Once it has loaded (cookies set), go to the start page.
    Timer {
        id: homeAfterTimer
        interval: 2000
        onTriggered: if (page.matchesHomeAfter(webView.url)) page.goHome()
    }

    WebView {
        id: webView
        anchors.fill: parent
        httpUserAgent: cfg.userAgent
        url: appWindow.homeUrl

        onUrlChanged: {
            console.log("[wrapper] url:", url)
            page.routeUrl(url)
        }
        onLoadingChanged: {
            console.log("[wrapper] loading:", loading, url)
            if (!loading && page.matchesHomeAfter(url)) homeAfterTimer.restart()
        }
        onTitleChanged: if (title) appWindow.pageTitle = title
        // Inject polyfills into every page before its own scripts run
        onViewInitialized: webView.loadFrameScript(Qt.resolvedUrl("../framescript.js"))
        // target=_blank / window.open: keep site + login pages inside, send the rest to the browser
        onOpenUrlInNewWindow: {
            console.log("[wrapper] new window:", url)
            if (page.isInternal(url)) webView.load(url)
            else Qt.openUrlExternally(url)
        }
    }

    Component.onCompleted: {
        appWindow.webPage = page
        WebEngineSettings.setPreference("general.useragent.override", cfg.userAgent)
        var types = { "boolean": WebEngineSettings.BoolPref, "number": WebEngineSettings.IntPref,
                      "string": WebEngineSettings.StringPref }
        for (var i = 0; i < cfg.prefs.length; i++) {
            var p = cfg.prefs[i]
            WebEngineSettings.setPreference(p.name, p.value, types[p.type])
        }
        // Page zoom. Set every start (also at zoom 1) so a value saved in the profile is replaced.
        WebEngineSettings.pixelRatio = defaultPixelRatio() * cfg.zoom
    }
}
