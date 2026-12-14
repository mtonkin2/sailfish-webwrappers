// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0
import "sitefetch.js" as Site
import "wrapper.js" as W

// "Add from URL": fetch a site's name, colour and icons, let the user check the result, then write
// wrappers/<id>.json, wrappers/<id>.png and the launcher entry.
Dialog {
    id: dialog
    allowedOrientations: Orientation.All

    property string initialUrl: ""
    property string dumpDir: ""          // test hook: save every icon candidate there
    property var site: null
    property bool fetching: false
    property string note: ""
    onNoteChanged: if (note) console.log("[add] note:", note)
    property int selected: -1            // index into composers (letter icon is last)
    property bool idTaken: false
    property bool userPicked: false
    property bool autoAccept: false      // test hook: press Create once an icon is picked

    readonly property string appsDir: StandardPaths.genericData + "/applications"
    readonly property var palette: ["#3a6fb5", "#c0392b", "#16a085", "#8e44ad", "#d35400", "#2c3e50", "#27ae60", "#b03a74"]

    function composers() {
        var list = []
        for (var i = 0; i < icons.count; i++) if (icons.itemAt(i)) list.push(icons.itemAt(i))
        list.push(letterIcon)
        return list
    }
    function selectedComposer() { var c = composers(); return selected >= 0 && selected < c.length ? c[selected] : null }
    function domainsList() {
        return domainsField.text.split(/[\s,]+/).map(function (d) { return d.trim().toLowerCase() })
                .filter(function (d) { return /^[a-z0-9.-]+\.[a-z0-9-]+$/.test(d) })
    }
    function fallbackColor(id) {
        var h = 0
        for (var i = 0; i < id.length; i++) h = (h * 31 + id.charCodeAt(i)) >>> 0
        return palette[h % palette.length]
    }

    function fetch() {
        var url = Site.normalizeUrl(urlField.text)
        if (!url) { note = qsTr("That doesn't look like a web address"); return }
        urlField.focus = false
        fetching = true
        site = null
        selected = -1
        userPicked = false
        note = ""
        iconModel.clear()
        Site.fetchSite(url, function (r) {
            fetching = false
            if (r.error) { note = r.error; return }
            if (r.failed) {
                note = qsTr("Could not reach %1, or it is restricted by bot protection. Please check the address.").arg(r.url)
                return
            }
            site = r
            urlField.text = r.url
            titleField.text = r.title
            idField.text = r.id
            domainsField.text = r.domains.join(", ")
            if (r.blocked)
                note = qsTr("Could not fetch %1, I only got handed a %2 error.").arg(r.url).arg(r.status) + " "
                     + ([403, 429, 503].indexOf(r.status) >= 0
                        ? qsTr("Probably bot protection: the name and icons are guesses.")
                        : qsTr("The name and icons are guesses."))
            for (var i = 0; i < r.icons.length; i++) iconModel.append({ src: r.icons[i].url, kind: r.icons[i].kind })
            pickTimer.restart()
        })
    }

    // Pick the best icon once all candidates have loaded (or after a timeout).
    function autoPick(force) {
        if (userPicked || !site) return
        var c = composers(), best = -1, bestQ = -1, pending = false
        for (var i = 0; i < c.length; i++) {
            if (c[i].failed) continue
            if (!c[i].ready) { pending = true; continue }
            if (c[i].quality > bestQ) { bestQ = c[i].quality; best = i }
        }
        if (pending && !force) return
        if (!pending) pickTimer.stop()
        // Hide candidates that look like a better one (same logo in another size)
        var order = []
        for (var m = 0; m < c.length - 1; m++) if (c[m].ready && !c[m].failed) order.push(m)
        order.sort(function (x, y) { return c[y].quality - c[x].quality })
        // Same look = average colour difference over 16 sample points below 20 (out of 255)
        function similar(a, b) {
            var x = a.split(","), y = b.split(","), sum = 0
            if (x.length !== y.length) return false
            for (var q = 0; q < x.length; q++) sum += Math.abs(x[q] - y[q])
            return sum / x.length < 20
        }
        var kept = []
        for (var n = 0; n < order.length; n++) {
            var dup = false
            for (var r = 0; r < kept.length && !dup; r++) dup = similar(kept[r], c[order[n]].signature)
            c[order[n]].duplicate = dup
            if (!dup) kept.push(c[order[n]].signature)
        }
        selected = best
        console.log("[add] picked", best, c[best] ? c[best].kind + " " + c[best].mode + " q=" + Math.round(bestQ) : "")
        if (dumpDir) {
            for (var j = 0; j < c.length; j++)
                if (c[j].ready && !c[j].failed && !c[j].duplicate)
                    console.log("[add] dump", c[j].saveTo(dumpDir + "/" + j + "-" + c[j].kind + "-" + c[j].mode + ".png"), c[j].source)
        }
        if (autoAccept && canAccept) acceptTimer.start()
    }
    Timer { id: acceptTimer; interval: 500; onTriggered: { console.log("[add] auto-accept"); dialog.accept() } }
    Timer { id: pickTimer; interval: 10000; onTriggered: dialog.autoPick(true) }

    function checkId() {
        idTaken = false
        var id = idField.text
        if (!W.validId(id)) return
        W.readRaw(appWindow.wrapperFile(id, "json"), function (text) {
            if (id === idField.text) idTaken = text.trim() !== ""
        })
    }

    canAccept: site !== null && !fetching && titleField.text.trim() !== "" && W.validId(idField.text)
               && !idTaken && domainsList().length > 0 && selected >= 0
               && selectedComposer() !== null && selectedComposer().ready

    onAccepted: {
        var id = idField.text, title = titleField.text.trim(), composer = selectedComposer()
        var png = appWindow.wrapperFile(id, "png")
        if (!composer.saveTo(png)) { appWindow.message = qsTr("Could not save the icon to %1").arg(png); return }
        var cfg = { id: id, title: title, url: site.url, ua: uaBox.currentIndex === 1 ? "desktop" : "mobile",
                    domains: domainsList(), color: composer.color }
        if (zoomBox.currentIndex > 0) cfg.zoom = [1, 1.25, 1.5][zoomBox.currentIndex]
        if (themeBox.currentIndex > 0) cfg.theme = ["dark", "light", "system"][themeBox.currentIndex]   // 0 = default (dark)
        var desktop = appsDir + "/" + W.RUNNER + "-" + id + ".desktop"
        var entry = W.desktopEntry(id, title, png)
        appWindow.saveWrapper(appWindow.wrapperFile(id, "json"), JSON.stringify(cfg, null, 4) + "\n", desktop, entry, title)
    }

    Component.onCompleted: if (initialUrl) { urlField.text = initialUrl; fetch() }

    ListModel { id: iconModel }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width

            DialogHeader { acceptText: qsTr("Create"); title: qsTr("Add from URL") }

            TextField {
                id: urlField
                width: parent.width
                label: qsTr("Web address")
                placeholderText: qsTr("e.g. boardgamearena.com")
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                EnterKey.iconSource: "image://theme/icon-m-search"
                EnterKey.onClicked: dialog.fetch()
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: dialog.site ? qsTr("Fetch again") : qsTr("Fetch")
                enabled: !dialog.fetching && urlField.text.trim() !== ""
                onClicked: dialog.fetch()
            }
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Medium
                running: dialog.fetching
                visible: running
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text !== ""
                text: dialog.note
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
            }

            Column {
                width: parent.width
                visible: dialog.site !== null

                SectionHeader { text: qsTr("Icon") }
                Flow {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    spacing: Theme.paddingLarge
                    Repeater {
                        id: icons
                        model: iconModel
                        IconComposer {
                            source: model.src
                            kind: model.kind
                            themeColor: dialog.site ? dialog.site.themeColor : ""
                            visible: !failed && !duplicate
                            selected: dialog.selected === index
                            onReadyChanged: if (ready) dialog.autoPick(false)
                            onFailedChanged: if (failed) dialog.autoPick(false)
                            onClicked: if (ready) { dialog.userPicked = true; dialog.selected = index }
                        }
                    }
                    IconComposer {
                        id: letterIcon
                        source: ""
                        kind: "letter"
                        letter: titleField.text.trim().charAt(0) || "?"
                        themeColor: dialog.site && dialog.site.themeColor ? dialog.site.themeColor
                                                                          : dialog.fallbackColor(idField.text)
                        selected: dialog.selected === icons.count
                        onClicked: { dialog.userPicked = true; dialog.selected = icons.count }
                    }
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: qsTr("Tap to choose. Site icons belong to their owners.")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    wrapMode: Text.Wrap
                }

                SectionHeader { text: qsTr("App") }
                TextField {
                    id: titleField
                    width: parent.width
                    label: qsTr("Name in the app grid")
                }
                TextField {
                    id: idField
                    width: parent.width
                    label: dialog.idTaken ? qsTr("Id already used: pick another") : qsTr("Id (lowercase letters and digits)")
                    errorHighlight: !W.validId(text) || dialog.idTaken
                    inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText | Qt.ImhPreferLowercase
                    onTextChanged: dialog.checkId()
                }
                TextField {
                    id: domainsField
                    width: parent.width
                    label: qsTr("Sites that stay in the app (and their subdomains)")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                    errorHighlight: dialog.domainsList().length === 0
                }
                ComboBox {
                    id: uaBox
                    label: qsTr("Site version")
                    menu: ContextMenu { MenuItem { text: qsTr("Mobile") } MenuItem { text: qsTr("Desktop") } }
                }
                ComboBox {
                    id: zoomBox
                    label: qsTr("Zoom")
                    menu: ContextMenu { MenuItem { text: "100 %" } MenuItem { text: "125 %" } MenuItem { text: "150 %" } }
                }
                ComboBox {
                    id: themeBox
                    label: qsTr("Colour scheme")
                    menu: ContextMenu {
                        MenuItem { text: qsTr("Dark") }
                        MenuItem { text: qsTr("Light") }
                        MenuItem { text: qsTr("As the site decides") }
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
