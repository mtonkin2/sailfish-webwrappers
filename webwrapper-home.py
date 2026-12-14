#!/usr/bin/env python3
# AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
# SPDX-License-Identifier: Unlicense
"""webwrapper-home - add, remove and list web wrappers for the shared runner (harbour-wrapperrunner).

No root needed: everything goes into your home. Needs the runner installed once (by root).

  webwrapper-home add CONFIG.json [--icon PNG] [--force]
  webwrapper-home remove ID... [--purge]     (or: remove --all [--purge])
  webwrapper-home list
  webwrapper-home run ID                     start from a terminal, log to stdout

CONFIG.json is the make-wrapper.js format (id, title, url, domains, color, and optionally ua,
theme, prefs, zoom, keepalive; plus "homeAfter", a list of URL regexps after which the app goes
back to the start page). "permissions" and "sandbox" are ignored: all wrappers share the runner's
sandbox. --icon takes an 8-bit RGB/RGBA PNG (e.g. a make-wrapper build's 172x172 icon); without
it the icon is a circle in "color", as make-wrapper.js draws it. The runner's own "Add from URL"
page (pull down in Web wrappers) does the same from a site's address, icon included.

Files per wrapper (the same ones the runner's "Add from URL" page writes):
  ~/.local/share/harbour-wrapperrunner/wrappers/<id>.json, <id>.png
  ~/.local/share/applications/harbour-wrapperrunner-<id>.desktop
An empty file there means "removed": the sandboxed runner can empty files but not delete them.
This tool deletes those leftovers, and moves wrappers from the old wrappers/<id>/ folders.
Its logins/cookies/cache (kept by remove, deleted by remove --purge):
  ~/.cache/harbour-wrapperrunner/harbour-wrapperrunner/<id>/
  ~/.local/share/harbour-wrapperrunner/harbour-wrapperrunner/<id>/
"""
import json
import math
import os
import re
import shutil
import struct
import sys
import tempfile
import time
import zlib

RUNNER = "harbour-wrapperrunner"
RUNNER_DESKTOP = "/usr/share/applications/%s.desktop" % RUNNER
HOME = os.path.expanduser("~")
DATA = os.path.join(HOME, ".local/share", RUNNER)
WRAPPERS = os.path.join(DATA, "wrappers")
APPS = os.path.join(HOME, ".local/share/applications")
ICON_SIZE = 256
THEMES = ("dark", "light", "system")


def die(msg):
    sys.exit("webwrapper-home: " + msg)


def desktop_path(wid):
    return os.path.join(APPS, "%s-%s.desktop" % (RUNNER, wid))


def config_path(wid):
    return os.path.join(WRAPPERS, wid + ".json")


def icon_path(wid):
    return os.path.join(WRAPPERS, wid + ".png")


def nonempty(path):
    try:
        return os.path.getsize(path) > 0
    except OSError:
        return False


def data_dirs(wid):
    """The wrapper's WebView profile and app data (the runner names itself RUNNER/<id>)."""
    return [os.path.join(HOME, base, RUNNER, RUNNER, wid) for base in (".cache", ".local/share", ".config")]


def check_id(wid):
    if not re.fullmatch(r"[a-z0-9]+", wid or ""):
        die("invalid id %r (lowercase letters and digits only)" % wid)
    return wid


# ---- config: same rules as make-wrapper.js and the runner's wrapper.js ----

def validate(cfg):
    if not isinstance(cfg, dict):
        die("config is not a JSON object")
    for k in ("id", "title", "url", "domains", "color"):
        if k not in cfg:
            die('config is missing "%s"' % k)
    if not isinstance(cfg["id"], str) or not re.fullmatch(r"[a-z0-9]+", cfg["id"]):
        die('"id" must be lowercase letters and digits only')
    if not re.match(r"https?://", str(cfg["url"])):
        die('"url" must start with http:// or https://')
    if not isinstance(cfg["domains"], list) or not cfg["domains"]:
        die('"domains" must be a non-empty array')
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", str(cfg["color"])):
        die('"color" must look like "#rrggbb"')
    if cfg.get("theme", "dark") not in THEMES:
        die('"theme" must be "dark", "light" or "system"')
    prefs = cfg.get("prefs", {})
    if not isinstance(prefs, dict):
        die('"prefs" must be an object of { "pref.name": value }')
    for k, v in prefs.items():
        if v is None or isinstance(v, (str, bool)):
            continue
        if isinstance(v, float) and not v.is_integer():
            die('pref "%s": Gecko float prefs are strings, write "%s"' % (k, v))
        if not isinstance(v, (int, float)):
            die('pref "%s" must be a string, number or boolean' % k)
    zoom = cfg.get("zoom", 1)
    if isinstance(zoom, bool) or not isinstance(zoom, (int, float)) or not 0.5 <= zoom <= 3:
        die('"zoom" must be a number between 0.5 and 3')
    ka = cfg.get("keepalive", 0)
    if isinstance(ka, bool) or not isinstance(ka, (int, float)) or not (ka == 0 or 1 <= ka <= 720):
        die('"keepalive" must be a number of minutes between 1 and 720')
    ha = cfg.get("homeAfter", [])
    if not isinstance(ha, list) or not all(isinstance(x, str) for x in ha):
        die('"homeAfter" must be an array of regular expression strings')
    for k in ("permissions", "sandbox"):
        if k in cfg:
            print('note: "%s" is ignored: wrappers share the runner\'s sandbox' % k)


# ---- PNG ----

def png_bytes(size, rows):
    def chunk(t, b):
        return struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + bytes(r) for r in rows)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def circle_icon(size, hexcolor):
    """Coloured disc with a white ring, the make-wrapper.js icon."""
    R, G, B = (int(hexcolor[i:i + 2], 16) for i in (1, 3, 5))
    c, r = size / 2, size / 2 - 1
    ring1, ring2 = r * 0.42, r * 0.58
    rows = []
    for y in range(size):
        row = bytearray()
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c)
            a = max(0.0, min(1.0, r - d + 0.5))
            w = max(0.0, min(1.0, min(d - ring1, ring2 - d) + 0.5))
            row += bytes((round(R + (255 - R) * w), round(G + (255 - G) * w),
                          round(B + (255 - B) * w), round(a * 255)))
        rows.append(row)
    return png_bytes(size, rows)


def read_png(path):
    """8-bit RGB/RGBA non-interlaced PNG -> (w, h, rows of RGBA tuples)."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        die("%s: not a PNG" % path)
    pos, idat, w, h, ch = 8, b"", None, None, None
    while pos < len(data):
        n, typ = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if typ == b"IHDR":
            w, h, bd, ct, _, _, il = struct.unpack(">IIBBBBB", body)
            if bd != 8 or ct not in (2, 6) or il:
                die("%s: need an 8-bit RGB/RGBA non-interlaced PNG" % path)
            ch = 4 if ct == 6 else 3
        elif typ == b"IDAT":
            idat += body
        elif typ == b"IEND":
            break
    if w is None:
        die("%s: no PNG header" % path)
    raw = zlib.decompress(idat)
    stride = w * ch
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - ch] if x >= ch else 0
            b = prev[x]
            c = prev[x - ch] if x >= ch else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line
    px = [[tuple(r[x * ch:x * ch + ch]) + ((255,) if ch == 3 else ()) for x in range(w)] for r in rows]
    return w, h, px


def scaled_icon(path, size):
    """Fit a PNG into size x size (area average, premultiplied alpha), centred, transparent edges."""
    w, h, px = read_png(path)
    s = max(w, h)                 # pad to a square first, so nothing is stretched
    ox, oy = (s - w) // 2, (s - h) // 2
    clear = (0, 0, 0, 0)

    def pixel(x, y):
        x, y = x - ox, y - oy
        return px[y][x] if 0 <= x < w and 0 <= y < h else clear

    step = s / size
    rows = []
    for ty in range(size):
        y0, y1 = ty * step, (ty + 1) * step
        row = bytearray()
        for tx in range(size):
            x0, x1 = tx * step, (tx + 1) * step
            acc = [0.0, 0.0, 0.0, 0.0]
            tot = 0.0
            y = int(y0)
            while y < y1 and y < s:
                wy = min(y + 1, y1) - max(y, y0)
                x = int(x0)
                while x < x1 and x < s:
                    wgt = (min(x + 1, x1) - max(x, x0)) * wy
                    r, g, b, a = pixel(x, y)
                    acc[0] += r * a * wgt
                    acc[1] += g * a * wgt
                    acc[2] += b * a * wgt
                    acc[3] += a * wgt
                    tot += wgt
                    x += 1
                y += 1
            rgb = [min(255, round(v / acc[3])) for v in acc[:3]] if acc[3] > 0 else [0, 0, 0]
            row += bytes(rgb + [min(255, round(acc[3] / tot))])
        rows.append(row)
    return png_bytes(size, rows)


# ---- files ----

def write_atomic(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp-")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data if isinstance(data, bytes) else data.encode())
        os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise


def exec_line(wid):
    """The launcher command for a wrapper.

    Lipstick (SFOS 5.2) links windows to launcher icons by scoring the desktop file's Exec against
    each window process's command line: it splits Exec on whitespace, skips invoker/sailjail/
    sailfish-qml and their options, and adds the length of every other token that equals an
    argument. To switch to a running app it takes the best window with a score above 0. So:
    - the id is passed as "harbour-wrapperrunner-<id>", a token only this wrapper's process has
      (and longer than "harbour-wrapperrunner", so it beats the runner's own launcher entry);
    - the shared "harbour-wrapperrunner" is quoted: lipstick keeps the quotes, so that token
      never matches and other wrappers' windows score 0;
    - invoker is explicit, without --single-instance: lipstick would add it otherwise, and its
      lock is named after the runner, so only one wrapper could run at a time. Lipstick's own
      window matching above already prevents a second copy of the same wrapper.
    """
    return ('/usr/bin/invoker --type=generic --id={r}-{id} -- /usr/bin/sailjail -p {r}.desktop '
            '/usr/bin/sailfish-qml "{r}" {r}-{id}').format(r=RUNNER, id=wid)


def desktop_entry(cfg):
    """Same text as the runner's wrapper.js desktopEntry()."""
    name = re.sub(r"[\r\n]+", " ", str(cfg["title"]))
    return ("[Desktop Entry]\n"
            "Type=Application\n"
            "Name=%s\n"
            "Icon=%s\n"
            "Exec=%s\n"
            "X-WebWrapper-Runner=%s\n" % (name, icon_path(cfg["id"]), exec_line(cfg["id"]), cfg["id"]))


def write_desktop(cfg):
    """Write the launcher entry last: the icon appears only once everything it needs is there."""
    entry, dpath = desktop_entry(cfg), desktop_path(cfg["id"])
    try:
        with open(dpath, encoding="utf-8") as f:
            old = f.read()
    except OSError:
        old = None
    if old == entry:
        return
    if old and old.split("Exec=")[-1].split("\n")[0] != exec_line(cfg["id"]):
        # Lipstick keeps an icon's Exec line cached while its desktop file exists (rewriting the
        # file is not enough), and uses it to link windows to the icon. Remove it, let lipstick
        # drop the icon, then add it again.
        os.unlink(dpath)
        time.sleep(3)
    write_atomic(dpath, entry)


def tidy():
    """Move wrappers from the old wrappers/<id>/ layout, delete emptied (removed) files."""
    if not os.path.isdir(WRAPPERS):
        return
    for name in sorted(os.listdir(WRAPPERS)):
        path = os.path.join(WRAPPERS, name)
        if os.path.isdir(path) and re.fullmatch(r"[a-z0-9]+", name):
            old_cfg, old_icon = os.path.join(path, "config.json"), os.path.join(path, "icon.png")
            if nonempty(old_cfg) and not nonempty(config_path(name)):
                if os.path.exists(old_icon):
                    os.replace(old_icon, icon_path(name))
                os.replace(old_cfg, config_path(name))
                try:
                    with open(config_path(name), encoding="utf-8") as f:
                        write_desktop(json.load(f))
                except (OSError, ValueError):
                    pass
                print("Moved %s to the new layout" % name)
            for f in ("launch", "config.json", "icon.png"):
                try:
                    os.unlink(os.path.join(path, f))
                except FileNotFoundError:
                    pass
            try:
                os.rmdir(path)
            except OSError:
                print("note: %s has unknown files, left in place" % path)
        elif os.path.isfile(path) and os.path.getsize(path) == 0:
            os.unlink(path)
    if os.path.isdir(APPS):
        for f in os.listdir(APPS):
            p = os.path.join(APPS, f)
            if f.startswith(RUNNER + "-") and f.endswith(".desktop") and os.path.getsize(p) == 0:
                os.unlink(p)


def cmd_add(args):
    cfg_path, icon, force = None, None, False
    it = iter(args)
    for a in it:
        if a == "--force":
            force = True
        elif a == "--icon":
            icon = next(it, None) or die("--icon needs a PNG file")
        elif a.startswith("-"):
            die("unknown option " + a)
        elif cfg_path:
            die("one config file only")
        else:
            cfg_path = a
    if not cfg_path:
        die("usage: webwrapper-home add CONFIG.json [--icon PNG] [--force]")
    try:
        with open(cfg_path, encoding="utf-8") as f:
            cfg = json.load(f)
    except (OSError, ValueError) as e:
        die("%s: %s" % (cfg_path, e))
    validate(cfg)
    wid = cfg["id"]
    if nonempty(config_path(wid)) and not force:
        die("%s is already added; use --force to replace its config/icon (logins are kept)" % wid)
    if not os.path.exists(RUNNER_DESKTOP):
        print("warning: the runner (%s) is not installed; the icon won't start until it is" % RUNNER)

    png = scaled_icon(icon, ICON_SIZE) if icon else circle_icon(ICON_SIZE, cfg["color"])
    write_atomic(icon_path(wid), png)
    write_atomic(config_path(wid), json.dumps(cfg, indent=4, ensure_ascii=False) + "\n")
    write_desktop(cfg)
    print("Added %s (%s). It is in the app grid; remove with: webwrapper-home remove %s"
          % (cfg["title"], wid, wid))


def installed_ids():
    ids = set()
    if os.path.isdir(WRAPPERS):
        ids.update(f[:-5] for f in os.listdir(WRAPPERS)
                   if f.endswith(".json") and re.fullmatch(r"[a-z0-9]+", f[:-5]) and nonempty(os.path.join(WRAPPERS, f)))
    if os.path.isdir(APPS):
        pre = RUNNER + "-"
        ids.update(f[len(pre):-8] for f in os.listdir(APPS)
                   if f.startswith(pre) and f.endswith(".desktop") and re.fullmatch(r"[a-z0-9]+", f[len(pre):-8]))
    return sorted(ids)


def cmd_remove(args):
    purge = "--purge" in args
    rest = [a for a in args if a != "--purge"]
    for a in rest:
        if a.startswith("-") and a != "--all":
            die("unknown option " + a)
    if "--all" in rest:
        ids = installed_ids()
        if not ids:
            print("No wrappers to remove.")
    else:
        ids = [check_id(a) for a in rest]
        if not ids:
            die("usage: webwrapper-home remove ID... [--purge]  |  remove --all [--purge]")
    for wid in ids:
        found = False
        if os.path.exists(desktop_path(wid)):    # launcher entry first
            os.unlink(desktop_path(wid))
            found = True
        for f in (config_path(wid), icon_path(wid)):
            if os.path.exists(f):
                os.unlink(f)
                found = True
        kept = [d for d in data_dirs(wid) if os.path.exists(d)]
        if purge:
            for d in kept:
                shutil.rmtree(d)
            if kept:
                found = True
        if not found:
            print("%s: not installed" % wid)
            continue
        print("Removed %s%s." % (wid, " and its logins/cookies" if purge and kept else ""))
        if kept and not purge:
            print("  Logins/cookies kept (delete with: webwrapper-home remove %s --purge)" % wid)
    # Leave no empty runner folders behind.
    for d in (WRAPPERS, DATA, os.path.join(HOME, ".cache", RUNNER, RUNNER), os.path.join(HOME, ".cache", RUNNER)):
        try:
            os.rmdir(d)
        except OSError:
            pass


def cmd_list(_args):
    ids = installed_ids()
    if not ids:
        print("No wrappers added.")
    for wid in ids:
        notes = []
        title = url = ""
        try:
            with open(config_path(wid), encoding="utf-8") as f:
                cfg = json.load(f)
            title, url = cfg.get("title", ""), cfg.get("url", "")
        except (OSError, ValueError):
            notes.append("config missing/broken")
        if not os.path.exists(desktop_path(wid)):
            notes.append("no launcher entry")
        print("%-14s %-24s %s%s" % (wid, title, url, ("  [" + "; ".join(notes) + "]") if notes else ""))
    if not os.path.exists(RUNNER_DESKTOP):
        print("warning: the runner (%s) is not installed" % RUNNER)


def cmd_run(args):
    if len(args) != 1:
        die("usage: webwrapper-home run ID")
    wid = check_id(args[0])
    if not nonempty(config_path(wid)):
        die("%s is not added" % wid)
    os.environ["QT_LOGGING_TO_CONSOLE"] = "1"
    os.execv("/usr/bin/sailjail", ["sailjail", "-o", "stdout", "-p", RUNNER + ".desktop",
                                   "/usr/bin/sailfish-qml", RUNNER, "%s-%s" % (RUNNER, wid)])


def main():
    if os.geteuid() == 0:
        die("run this as your normal user, not root: wrappers live in your home")
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help", "help"):
        print(__doc__.strip())
        sys.exit(0 if len(sys.argv) >= 2 else 1)
    cmds = {"add": cmd_add, "remove": cmd_remove, "uninstall": cmd_remove, "list": cmd_list, "run": cmd_run}
    cmd = cmds.get(sys.argv[1]) or die("unknown command %r (add, remove, list, run)" % sys.argv[1])
    tidy()
    cmd(sys.argv[2:])


if __name__ == "__main__":
    main()
