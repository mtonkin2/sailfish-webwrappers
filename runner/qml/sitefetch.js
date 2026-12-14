.pragma library
// AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
// SPDX-License-Identifier: Unlicense
// Reads a site's name, theme colour and icon candidates for the "Add from URL" page.
// Sources, best first: web app manifest (icons with sizes, "maskable" ones are made for cropping),
// <link rel="apple-touch-icon"> (180 px tiles), <link rel="icon"> (any size, SVG), then the
// well-known paths (/apple-touch-icon.png, /favicon.ico), which also work when the HTML can't be
// read (e.g. a Cloudflare challenge page).

var UA = "Mozilla/5.0 (Android 15; Mobile; rv:140.0) Gecko/140.0 Firefox/140.0"

function normalizeUrl(input) {
    var u = String(input).trim()
    if (!u) return ""
    if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(u)) u = "https://" + u
    if (!/^https?:\/\/[^\/?#\s]+/i.test(u)) return ""
    if (/^https?:\/\/[^\/?#]+$/i.test(u)) u += "/"
    return u
}

function origin(u) { var m = String(u).match(/^([a-z]+:\/\/[^\/?#]+)/i); return m ? m[1] : "" }
function host(u) { var m = String(u).match(/^[a-z]+:\/\/(?:[^@\/?#]*@)?([^\/:?#]+)/i); return m ? m[1].toLowerCase() : "" }

// Resolve a link found in a page (absolute, //host, /path, relative, data:).
function resolve(base, ref) {
    ref = String(ref || "").trim()
    if (!ref) return ""
    if (/^[a-z][a-z0-9+.-]*:/i.test(ref)) return ref
    if (ref.indexOf("//") === 0) return base.split(":")[0] + ":" + ref
    if (ref.charAt(0) === "/") return origin(base) + ref
    var dir = base.replace(/[?#].*$/, "").replace(/[^\/]*$/, "")
    var parts = (dir + ref).replace(/^[a-z]+:\/\/[^\/]+/i, "").split("/"), out = []
    for (var i = 0; i < parts.length; i++) {
        if (parts[i] === "..") out.pop()
        else if (parts[i] !== ".") out.push(parts[i])
    }
    return origin(base) + (out[0] === "" ? "" : "/") + out.join("/")
}

// example.co.uk -> example.co.uk, www.boardgamearena.com -> boardgamearena.com
function apex(h) {
    var p = h.split(".")
    if (p.length <= 2) return h
    var sld = p[p.length - 2], tld = p[p.length - 1]
    if (tld.length === 2 && sld.length <= 3 && /^(co|com|net|org|gov|edu|ac|or|ne|go)$/.test(sld))
        return p.slice(-3).join(".")
    return p.slice(-2).join(".")
}

function brand(h) { return apex(h).split(".")[0] }

function decodeEntities(s) {
    return String(s).replace(/&(#x[0-9a-f]+|#[0-9]+|amp|lt|gt|quot|apos|nbsp);/gi, function (m, e) {
        var l = e.toLowerCase()
        if (l.charAt(0) === "#")
            return String.fromCharCode(l.charAt(1) === "x" ? parseInt(l.slice(2), 16) : parseInt(l.slice(1), 10))
        return { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " }[l]
    }).replace(/\s+/g, " ").trim()
}

function attr(tag, name) {
    var m = tag.match(new RegExp("\\s" + name + "\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", "i"))
    return m ? decodeEntities(m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4]) : ""
}

// Largest edge from a "sizes" attribute ("16x16 32x32", "any" = scalable).
function maxSize(sizes) {
    var best = 0, s = String(sizes || "").toLowerCase()
    if (s.indexOf("any") >= 0) return 512
    s.replace(/(\d+)x(\d+)/g, function (m, w, h) { best = Math.max(best, Math.min(+w, +h)) })
    return best
}

// GET with redirects followed by hand (Qt 5.6's XHR doesn't). done(status, text, finalUrl)
function get(url, done, hops) {
    hops = hops || 0
    var x = new XMLHttpRequest()
    x.onreadystatechange = function () {
        if (x.readyState !== XMLHttpRequest.DONE) return
        var text = x.responseText || "", loc = x.getResponseHeader("Location")
        if (!(x.status >= 300 && x.status < 400)) loc = ""
        // Qt sometimes hands over the redirect page itself ("301 Moved Permanently", status 200)
        if (!loc && text.length < 2000 && /<title>\s*30[12378]\b/i.test(text)) {
            var m = text.match(/href\s*=\s*["']([^"']+)["']/i)
            if (m) loc = decodeEntities(m[1])
        }
        if (loc && hops < 6) { get(resolve(url, loc), done, hops + 1); return }
        done(x.status, text, url)
    }
    x.open("GET", url)
    try { x.setRequestHeader("User-Agent", UA) } catch (e) {}
    x.setRequestHeader("Accept", "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8")
    x.send()
}

function parseHtml(base, html) {
    var r = { title: "", siteName: "", appName: "", themeColor: "", manifest: "", icons: [], hosts: [] }
    var bm = html.match(/<base\s[^>]*>/i)
    if (bm && attr(bm[0], "href")) base = resolve(base, attr(bm[0], "href"))
    var t = html.match(/<title[^>]*>([\s\S]*?)<\/title>/i)
    if (t) r.title = decodeEntities(t[1])
    var metas = html.match(/<meta\s[^>]*>/gi) || []
    for (var i = 0; i < metas.length; i++) {
        var key = (attr(metas[i], "property") || attr(metas[i], "name")).toLowerCase()
        var val = attr(metas[i], "content")
        if (key === "og:site_name") r.siteName = val
        else if (key === "application-name" || key === "apple-mobile-web-app-title") r.appName = r.appName || val
        else if (key === "theme-color" && !r.themeColor && !/prefers-color-scheme:\s*dark/i.test(attr(metas[i], "media")))
            r.themeColor = val
    }
    var links = html.match(/<link\s[^>]*>/gi) || []
    for (var j = 0; j < links.length; j++) {
        var rel = attr(links[j], "rel").toLowerCase(), href = attr(links[j], "href")
        if (!href) continue
        if (/(^|\s)manifest(\s|$)/.test(rel)) r.manifest = resolve(base, href)
        else if (/apple-touch-icon/.test(rel))
            r.icons.push({ url: resolve(base, href), size: maxSize(attr(links[j], "sizes")) || 180, kind: "apple" })
        else if (/(^|\s)icon(\s|$)/.test(rel)) {
            var type = attr(links[j], "type").toLowerCase(), u = resolve(base, href)
            var svg = type.indexOf("svg") >= 0 || /\.svg(\?|$)/i.test(u)
            r.icons.push({ url: u, size: svg ? 512 : (maxSize(attr(links[j], "sizes")) || (/\.ico(\?|$)/i.test(u) ? 32 : 64)),
                           kind: svg ? "svg" : "icon" })
        }
    }
    // Hosts the page loads from (CDNs that may belong in "domains")
    html.replace(/(?:src|href)\s*=\s*["']?(https?:)?\/\/([a-z0-9.-]+)/gi, function (m, s, h) {
        h = h.toLowerCase()
        if (r.hosts.indexOf(h) < 0) r.hosts.push(h)
    })
    return r
}

// Calls done({ url, title, themeColor, backgroundColor, icons: [{url, size, kind, maskable}],
//              domains: [...], id, blocked, status }); missing data just stays empty.
// Only when the site gives no answer at all: done({ failed: true, status: 0, url }).
function fetchSite(input, done) {
    var url = normalizeUrl(input)
    if (!url) { done({ error: "Not a web address" }); return }
    var h = host(url), result = {
        url: url, title: "", themeColor: "", backgroundColor: "", icons: [], blocked: false,
        id: brand(h).replace(/[^a-z0-9]/g, "").slice(0, 24) || "site",
        domains: [apex(h)]
    }
    var pending = 0
    function finish() {
        if (--pending > 0) return
        // Well-known fallbacks (cheap: failed loads are dropped by the page)
        var o = origin(url)
        result.icons.push({ url: o + "/apple-touch-icon.png", size: 180, kind: "apple" })
        result.icons.push({ url: o + "/favicon.ico", size: 32, kind: "icon" })
        var seen = {}, icons = []
        for (var i = 0; i < result.icons.length; i++) {
            var ic = result.icons[i]
            if (!ic.url || seen[ic.url]) continue
            seen[ic.url] = true
            icons.push(ic)
        }
        icons.sort(function (a, b) { return rank(b) - rank(a) })
        result.icons = icons.slice(0, 8)
        if (!result.title) {
            var b = brand(h)
            result.title = b.charAt(0).toUpperCase() + b.slice(1)
        }
        done(result)
    }
    pending++
    get(url, function (status, html, finalUrl) {
        result.status = status
        // No answer at all (offline, unknown host, TLS failure): nothing to guess from
        if (status === 0) { done({ failed: true, status: 0, url: url }); return }
        if (status < 200 || status >= 400) result.blocked = true
        if (finalUrl !== url && host(finalUrl)) {          // redirected: start page and links from there
            url = finalUrl
            result.url = finalUrl
            if (result.domains.indexOf(apex(host(finalUrl))) < 0) result.domains.push(apex(host(finalUrl)))
        }
        var p = parseHtml(url, html)
        result.themeColor = p.themeColor
        // A blocked request returns the protection page ("Just a moment..."): ignore its title
        if (!result.blocked) result.title = p.appName || p.siteName || shortTitle(p.title)
        console.log("[add] page", status, "title:", JSON.stringify(p.title), "app:", JSON.stringify(p.appName),
                    "site:", JSON.stringify(p.siteName), "theme:", p.themeColor, "manifest:", p.manifest)
        result.icons = result.icons.concat(p.icons)
        var b = brand(h)
        for (var i = 0; i < p.hosts.length; i++) {
            var a = apex(p.hosts[i])
            if (a !== result.domains[0] && result.domains.indexOf(a) < 0 && a.split(".")[0].indexOf(b) >= 0)
                result.domains.push(a)
        }
        if (p.manifest) {
            pending++
            get(p.manifest, function (st, text) {
                try {
                    var m = JSON.parse(text)
                    if (m.short_name && String(m.short_name).length <= 16) result.title = String(m.short_name)
                    else if (m.name && !result.title) result.title = String(m.name)
                    if (m.theme_color) result.themeColor = result.themeColor || String(m.theme_color)
                    if (m.background_color) result.backgroundColor = String(m.background_color)
                    var icons = Array.isArray(m.icons) ? m.icons : []
                    for (var k = 0; k < icons.length; k++) {
                        if (!icons[k].src) continue
                        var purpose = String(icons[k].purpose || "any")
                        var u = resolve(p.manifest, icons[k].src)
                        var svg = /svg/.test(String(icons[k].type)) || /\.svg(\?|$)/i.test(u)
                        result.icons.push({ url: u, size: svg ? 512 : maxSize(icons[k].sizes) || 128,
                                            kind: purpose.indexOf("maskable") >= 0 ? "maskable" : (svg ? "svg" : "manifest"),
                                            maskable: purpose.indexOf("maskable") >= 0 })
                    }
                } catch (e) { console.log("[add] manifest unreadable:", p.manifest) }
                finish()
            })
        }
        finish()
    })
}

// "Board Game Arena | Play board games online" -> "Board Game Arena"
function shortTitle(t) {
    var parts = String(t).split(/\s+[|\u2013\u2014·:-]\s+/)
    return parts[0].length >= 2 ? parts[0].trim() : String(t).trim()
}

// Preference before the images are loaded (the page re-ranks with real sizes).
function rank(ic) {
    var bonus = { maskable: 60, apple: 40, manifest: 30, svg: 20, icon: 0 }[ic.kind] || 0
    return Math.min(ic.size, 512) + bonus
}
