// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
import QtQuick 2.0
import Sailfish.Silica 1.0

// One launcher-icon candidate: loads an image (or draws a letter when source is empty), looks at
// its pixels and composes a 256x256 round icon:
//  - "maskable" manifest icons and square tiles with an opaque background (apple-touch icons)
//    fill the circle (corners cropped);
//  - logos that are already round keep their size;
//  - transparent glyphs (most favicons, SVG logos) go on a background colour, at 62% size.
// quality ranks candidates: how close the source resolution is to what the launcher needs.
Item {
    id: root

    property string source: ""          // empty: letter icon
    property string kind: "icon"        // maskable | apple | manifest | svg | icon | letter
    property string themeColor: ""      // site's theme colour (background hint)
    property string letter: "?"
    property bool selected: false

    readonly property bool ready: source === "" || (img.status === Image.Ready && painted)
    readonly property bool failed: source !== "" && (img.status === Image.Error || blank
                                   || (img.status === Image.Ready && img.implicitWidth < 16))
    property bool blank: false          // drew nothing (e.g. an SVG Qt can't render)
    property bool duplicate: false      // looks like a better candidate (set by the page)
    property string signature: ""       // coarse look of the result, to spot duplicates
    property real quality: 0
    property string color: ""           // background colour used, "#rrggbb"
    property bool painted: false
    property string mode: ""

    signal clicked

    readonly property int size: 256
    width: Theme.itemSizeExtraLarge
    height: width

    function saveTo(path) { return canvas.save(path) }

    onLetterChanged: if (source === "") canvas.requestPaint()
    onThemeColorChanged: canvas.requestPaint()

    // ---- colours ----
    function clamp(v) { return Math.max(0, Math.min(255, Math.round(v))) }
    function hex(c) {
        function h2(v) { var s = clamp(v).toString(16); return s.length < 2 ? "0" + s : s }
        return "#" + h2(c[0]) + h2(c[1]) + h2(c[2])
    }
    function parseColor(s) {
        s = String(s || "").trim()
        var m = s.match(/^#([0-9a-f]{3})$/i)
        if (m) return [parseInt(m[1][0] + m[1][0], 16), parseInt(m[1][1] + m[1][1], 16), parseInt(m[1][2] + m[1][2], 16)]
        m = s.match(/^#([0-9a-f]{6})([0-9a-f]{2})?$/i)
        if (m) return [parseInt(m[1].slice(0, 2), 16), parseInt(m[1].slice(2, 4), 16), parseInt(m[1].slice(4, 6), 16)]
        m = s.match(/^rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)/i)
        if (m) return [+m[1], +m[2], +m[3]]
        if (/^[a-z]+$/i.test(s)) {                     // CSS colour names, via Qt
            var c = Qt.darker(s, 1.0)
            if (c && (c.r + c.g + c.b > 0 || s.toLowerCase() === "black")) return [c.r * 255, c.g * 255, c.b * 255]
        }
        return null
    }
    function luminance(c) {
        function ch(v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * ch(c[0]) + 0.7152 * ch(c[1]) + 0.0722 * ch(c[2])
    }
    function contrast(a, b) {
        var la = luminance(a), lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }
    function pickBackground(fg) {
        var options = [], theme = parseColor(themeColor)
        if (theme) options.push(theme)
        options.push([255, 255, 255], [32, 33, 36])
        for (var i = 0; i < options.length; i++) if (contrast(options[i], fg) >= 2.2) return options[i]
        return luminance(fg) > 0.4 ? [32, 33, 36] : [255, 255, 255]
    }

    // ---- pixel analysis of the image drawn into the canvas (fit, centred) ----
    function analyse(d, S) {
        function px(x, y) { var i = (Math.round(y) * S + Math.round(x)) * 4; return [d[i], d[i + 1], d[i + 2], d[i + 3]] }
        var edge = { n: 0, opaque: 0, sum: [0, 0, 0], min: [255, 255, 255], max: [0, 0, 0] }
        for (var t = 2; t < S - 2; t += 6) {
            var pts = [[t, 2], [t, S - 3], [2, t], [S - 3, t]]
            for (var k = 0; k < 4; k++) {
                var p = px(pts[k][0], pts[k][1])
                edge.n++
                if (p[3] > 200) {
                    edge.opaque++
                    for (var c = 0; c < 3; c++) {
                        edge.sum[c] += p[c]
                        edge.min[c] = Math.min(edge.min[c], p[c]); edge.max[c] = Math.max(edge.max[c], p[c])
                    }
                }
            }
        }
        var edgeColor = edge.opaque ? [edge.sum[0] / edge.opaque, edge.sum[1] / edge.opaque, edge.sum[2] / edge.opaque] : null
        var spread = 0
        for (var c2 = 0; c2 < 3; c2++) spread = Math.max(spread, edge.max[c2] - edge.min[c2])
        var ring = 0, rn = 64
        for (var a = 0; a < rn; a++) {
            var ang = a / rn * 2 * Math.PI
            if (px(S / 2 + Math.cos(ang) * S * 0.46, S / 2 + Math.sin(ang) * S * 0.46)[3] > 200) ring++
        }
        // Content: opaque pixels for transparent images; pixels unlike the background for tiles.
        var tile = edge.opaque / edge.n >= 0.9
        var g = [0, 0, 0], gw = 0, cover = 0, cells = 0, pts2 = []
        var bx0 = S, by0 = S, bx1 = -1, by1 = -1
        for (var y = 0; y < S; y += 2) for (var x = 0; x < S; x += 2) {
            var q = px(x, y), w = q[3] / 255
            cells++
            if (q[3] > 128) cover++
            g[0] += q[0] * w; g[1] += q[1] * w; g[2] += q[2] * w; gw += w
            var content = tile ? q[3] > 128 && edgeColor
                                 && Math.abs(q[0] - edgeColor[0]) + Math.abs(q[1] - edgeColor[1]) + Math.abs(q[2] - edgeColor[2]) > 60
                               : q[3] > 60
            if (content) {
                pts2.push(x, y)
                bx0 = Math.min(bx0, x); by0 = Math.min(by0, y); bx1 = Math.max(bx1, x); by1 = Math.max(by1, y)
            }
        }
        var cx = S / 2, cy = S / 2, dmax = 0
        if (bx1 >= 0) {
            cx = (bx0 + bx1) / 2; cy = (by0 + by1) / 2
            for (var n = 0; n < pts2.length; n += 2) dmax = Math.max(dmax, Math.sqrt(Math.pow(pts2[n] - cx, 2) + Math.pow(pts2[n + 1] - cy, 2)))
        }
        return {
            edgeOpaque: edge.opaque / edge.n, edgeColor: edgeColor, edgeUniform: spread < 40,
            ringOpaque: ring / rn,
            glyphColor: gw ? [g[0] / gw, g[1] / gw, g[2] / gw] : [0, 0, 0],
            coverage: cover / cells,
            hasContent: bx1 >= 0, cx: cx, cy: cy, dmax: Math.max(dmax, 1),
            side: Math.max(bx1 - bx0, by1 - by0, 1)
        }
    }

    // Round, anti-aliased edge: take the square result as a pattern and fill a circle with it
    // (Qt's canvas ignores destination-in, and clip paths have jagged edges).
    function roundMask(ctx, S) {
        var data = ctx.getImageData(0, 0, S, S), d = data.data, sig = []
        for (var gy = 1; gy < 8; gy += 2) for (var gx = 1; gx < 8; gx += 2) {
            var i = ((gy * S / 8) * S + gx * S / 8) * 4
            sig.push(d[i], d[i + 1], d[i + 2])
        }
        ctx.clearRect(0, 0, S, S)
        ctx.fillStyle = ctx.createPattern(data, "no-repeat")
        ctx.beginPath(); ctx.arc(S / 2, S / 2, S / 2 - 1, 0, 2 * Math.PI); ctx.fill()
        return sig.join(",")
    }

    function paintLetter(ctx, S) {
        var bg = parseColor(themeColor) || [58, 111, 181]
        var fg = contrast(bg, [255, 255, 255]) >= 2.2 ? [255, 255, 255] : [32, 33, 36]
        ctx.fillStyle = hex(bg)
        ctx.beginPath(); ctx.arc(S / 2, S / 2, S / 2 - 1, 0, 2 * Math.PI); ctx.fill()
        ctx.fillStyle = hex(fg)
        ctx.font = "bold " + Math.round(S * 0.52) + "px \"" + Theme.fontFamilyHeading + "\""
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        ctx.fillText(String(letter).toUpperCase(), S / 2, S / 2 + S * 0.03)
        root.color = hex(bg)
        root.mode = "letter"
        root.quality = 30      // a real logo wins unless it is very blurry
    }

    Image {
        id: img
        width: 1; height: 1
        opacity: 0
        asynchronous: true
        source: root.source
        // SVGs render at the size we ask for: ask for the full icon size
        sourceSize: /\.svg(\?|$)/i.test(root.source) || root.kind === "svg" ? Qt.size(root.size, root.size) : undefined
        onStatusChanged: if (status === Image.Ready) canvas.requestPaint()
    }

    Canvas {
        id: canvas
        width: root.size; height: root.size
        scale: root.width / root.size
        transformOrigin: Item.TopLeft
        renderStrategy: Canvas.Immediate
        visible: root.ready && !root.failed

        Component.onCompleted: if (root.source === "") requestPaint()

        onPaint: {
            var ctx = getContext("2d"), S = root.size
            ctx.reset()
            ctx.clearRect(0, 0, S, S)
            if (root.source === "") { paintLetter(ctx, S); root.painted = true; return }
            if (img.status !== Image.Ready || root.failed) return
            var w = img.implicitWidth, h = img.implicitHeight
            var f = Math.min(S / w, S / h)
            ctx.drawImage(img, (S - w * f) / 2, (S - h * f) / 2, w * f, h * f)
            var s = analyse(ctx.getImageData(0, 0, S, S).data, S)
            ctx.clearRect(0, 0, S, S)
            if (!s.hasContent || s.coverage < 0.005) { root.blank = true; return }

            // Layout: where the content goes and how big. Content is re-centred and scaled so its
            // farthest pixel stays inside the circle (tiles, round logos) or so it sits at a
            // consistent size on the background (glyphs).
            var mode, bg, k = 1, cx = S / 2, cy = S / 2
            if (root.kind === "maskable") { mode = "maskable"; bg = s.edgeColor || s.glyphColor }
            else if (s.edgeOpaque >= 0.9) {
                mode = "tile"; bg = s.edgeColor
                if (s.edgeUniform) { k = Math.min(1.25, 0.86 * (S / 2) / s.dmax); cx = s.cx; cy = s.cy }
            }
            else if (s.ringOpaque >= 0.85) {
                // round or rounded-square logo: keep it whole, on a contrasting background
                mode = "round"; bg = pickBackground(s.glyphColor); k = Math.min(1, 0.97 * (S / 2) / s.dmax)
                cx = s.cx; cy = s.cy
            }
            else {
                mode = "glyph"; bg = pickBackground(s.glyphColor)
                k = Math.min(0.60 * S / s.side, 0.40 * S / s.dmax, 4); cx = s.cx; cy = s.cy
            }

            ctx.fillStyle = hex(bg)
            ctx.fillRect(0, 0, S, S)
            if (mode === "maskable") {
                var cf = Math.max(S / w, S / h)
                ctx.drawImage(img, (S - w * cf) / 2, (S - h * cf) / 2, w * cf, h * cf)
            } else {
                // pass-1 placement (fit, centred), then scale by k around the content centre
                var x0 = (S - w * f) / 2, y0 = (S - h * f) / 2
                ctx.drawImage(img, S / 2 + (x0 - cx) * k, S / 2 + (y0 - cy) * k, w * f * k, h * f * k)
            }
            root.signature = roundMask(ctx, S)
            // Resolution check: the image is shown at `shown` of the icon width, and launcher icons
            // are up to 172 px; quality 100 = enough source pixels for that.
            var shown = w * (mode === "maskable" ? Math.max(S / w, S / h) : f * k) / S
            var natural = w, need = 172 * shown
            var bonus = { maskable: 15, apple: 10, svg: 12, manifest: 8, icon: 0 }[root.kind] || 0
            root.quality = Math.min(1, natural / need) * 100 + bonus
            root.color = hex(bg)
            root.mode = mode
            root.painted = true
            console.log("[add] icon", root.kind, mode, w + "x" + h, "quality", Math.round(root.quality), root.source)
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Theme.paddingSmall
        radius: width / 2
        color: "transparent"
        border.width: root.selected ? 3 : 0
        border.color: Theme.highlightColor
    }
    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Small
        running: !root.ready && !root.failed
    }
    MouseArea { anchors.fill: parent; onClicked: root.clicked() }
}
