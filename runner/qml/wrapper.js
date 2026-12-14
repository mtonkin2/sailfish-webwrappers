.pragma library
// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
// Turns a wrapper config.json (the make-wrapper.js schema) into the settings the runner applies.
// Same defaults and checks as make-wrapper.js, so one JSON works with both.

var UAS = {
    mobile: "Mozilla/5.0 (Android 15; Mobile; rv:140.0) Gecko/140.0 Firefox/140.0",
    desktop: "Mozilla/5.0 (X11; Linux aarch64; rv:140.0) Gecko/20100101 Firefox/140.0"
}
// Single sign-on providers that must stay inside the app during login.
var SSO = ["accounts.google.com", "appleid.apple.com", "login.microsoftonline.com", "login.live.com"]
// Faster scrolling than the Sailfish defaults (see the sailfish-webwrappers README).
var DEFAULT_PREFS = {
    "apz.content_response_timeout": 100,
    "layout.css.touch_action.enabled": true,
    "apz.y_skate_size_multiplier": "3.0",
    "apz.y_stationary_size_multiplier": "3.0"
}
var THEME_PREFS = {
    dark: { "layout.css.prefers-color-scheme.content-override": 0, "ui.systemUsesDarkTheme": 1 },
    light: { "layout.css.prefers-color-scheme.content-override": 1, "ui.systemUsesDarkTheme": 0 },
    system: {}
}

function validId(id) { return /^[a-z0-9]+$/.test(String(id)) }

function assign(dst, src) { for (var k in src) if (src.hasOwnProperty(k)) dst[k] = src[k]; return dst }

// Returns { cfg: {...} } or { error: "..." }.
function resolve(raw, expectedId) {
    function fail(msg) { return { error: msg } }
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return fail("config is not a JSON object")
    var req = ["id", "title", "url", "domains", "color"]
    for (var i = 0; i < req.length; i++)
        if (raw[req[i]] === undefined) return fail('config is missing "' + req[i] + '"')
    if (!validId(raw.id)) return fail('"id" must be lowercase letters and digits only')
    if (expectedId !== undefined && raw.id !== expectedId)
        return fail('config id "' + raw.id + '" does not match its folder "' + expectedId + '"')
    if (!/^https?:\/\//.test(raw.url)) return fail('"url" must start with http:// or https://')
    if (!Array.isArray(raw.domains) || !raw.domains.length) return fail('"domains" must be a non-empty array')
    if (!/^#[0-9a-fA-F]{6}$/.test(raw.color)) return fail('"color" must look like "#rrggbb"')

    var theme = raw.theme === undefined ? "dark" : raw.theme
    if (!THEME_PREFS.hasOwnProperty(theme)) return fail('"theme" must be "dark", "light" or "system"')
    if (raw.prefs !== undefined && (typeof raw.prefs !== "object" || raw.prefs === null || Array.isArray(raw.prefs)))
        return fail('"prefs" must be an object of { "pref.name": value }')
    var merged = assign(assign(assign({}, DEFAULT_PREFS), THEME_PREFS[theme]), raw.prefs || {})
    var prefs = []
    for (var k in merged) {
        if (!merged.hasOwnProperty(k)) continue
        var v = merged[k]
        if (v === null) continue
        var t = typeof v
        if (t !== "string" && t !== "number" && t !== "boolean")
            return fail('pref "' + k + '" must be a string, number or boolean')
        if (t === "number" && v % 1 !== 0)
            return fail('pref "' + k + '": Gecko float prefs are strings, write "' + v + '"')
        prefs.push({ name: k, value: v, type: t })
    }

    var zoom = raw.zoom === undefined ? 1 : raw.zoom
    if (typeof zoom !== "number" || !(zoom >= 0.5 && zoom <= 3)) return fail('"zoom" must be a number between 0.5 and 3')
    var keepalive = raw.keepalive === undefined ? 0 : raw.keepalive
    if (typeof keepalive !== "number" || !(keepalive === 0 || (keepalive >= 1 && keepalive <= 720)))
        return fail('"keepalive" must be a number of minutes between 1 and 720')

    // Runner extra: URL patterns (regular expressions) after which the app goes back to the start
    // page, e.g. an OAuth return page that expects to run in a popup.
    var homeAfter = []
    if (raw.homeAfter !== undefined) {
        if (!Array.isArray(raw.homeAfter)) return fail('"homeAfter" must be an array of regular expressions')
        for (var j = 0; j < raw.homeAfter.length; j++) {
            try { homeAfter.push(new RegExp(String(raw.homeAfter[j]))) }
            catch (e) { return fail('"homeAfter": bad regular expression ' + raw.homeAfter[j]) }
        }
    }

    var ua = raw.ua === undefined ? "mobile" : String(raw.ua)
    return { cfg: {
        id: raw.id,
        title: String(raw.title).replace(/[\r\n]+/g, " "),
        url: raw.url,
        color: raw.color,
        userAgent: UAS[ua] || ua,
        domains: raw.domains.map(function (d) { return String(d).toLowerCase() }).concat(SSO),
        prefs: prefs,
        zoom: zoom,
        keepalive: keepalive,
        homeAfter: homeAfter
    } }
}

// Read a local file. Calls done(text) or done(null, error).
function readFile(path, done) {
    var xhr = new XMLHttpRequest()
    xhr.onreadystatechange = function () {
        if (xhr.readyState !== XMLHttpRequest.DONE) return
        // file:// requests report status 0
        if ((xhr.status === 200 || xhr.status === 0) && xhr.responseText) done(xhr.responseText)
        else done(null, "cannot read " + path)
    }
    xhr.open("GET", "file://" + path)
    xhr.send()
}

function loadConfig(path, expectedId, done) {
    readFile(path, function (text, err) {
        if (text === null) return done({ error: err })
        var raw
        try { raw = JSON.parse(text) } catch (e) { return done({ error: path + ": " + e.message }) }
        done(resolve(raw, expectedId))
    })
}

// ---- files (the runner's sandbox allows its own folders and, via the runner's Sailjail profile,
// ~/.local/share/applications). QML can write files (XHR PUT) but can't delete them or create
// folders, so wrappers are flat files: wrappers/<id>.json + wrappers/<id>.png, and "removing"
// empties them (webwrapper-home cleans up empty files). ----

var RUNNER = "harbour-wrapperrunner"

// Text of a file, "" if missing or empty.
function readRaw(path, done) {
    var xhr = new XMLHttpRequest()
    xhr.onreadystatechange = function () {
        if (xhr.readyState === XMLHttpRequest.DONE) done(xhr.responseText || "")
    }
    xhr.open("GET", "file://" + path)
    xhr.send()
}

// Write text to a file; done(true) once it reads back the same.
function writeFile(path, text, done) {
    var xhr = new XMLHttpRequest()
    xhr.onreadystatechange = function () {
        if (xhr.readyState !== XMLHttpRequest.DONE) return
        readRaw(path, function (back) { done(back === text) })
    }
    xhr.open("PUT", "file://" + path)
    xhr.send(text)
}

// Same launcher command as webwrapper-home (see its exec_line() for why it looks like this).
function execLine(id) {
    return "/usr/bin/invoker --type=generic --id=" + RUNNER + "-" + id + " -- /usr/bin/sailjail -p "
            + RUNNER + ".desktop /usr/bin/sailfish-qml \"" + RUNNER + "\" " + RUNNER + "-" + id
}

function desktopEntry(id, title, iconPath) {
    return "[Desktop Entry]\nType=Application\nName=" + String(title).replace(/[\r\n]+/g, " ")
            + "\nIcon=" + iconPath + "\nExec=" + execLine(id) + "\nX-WebWrapper-Runner=" + id + "\n"
}
