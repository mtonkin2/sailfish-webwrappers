<!-- AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin. -->
<!-- SPDX-License-Identifier: Unlicense -->

# Sailfish Wrapper GUI Builder: Plan

A Silica app ("Wrapper Builder") that turns a URL into a Sailfish web wrapper app, with icon, cover actions, and Sailjail permissions, installable and uninstallable without root.

## Design goals

- One screen: paste URL, review pre-filled form, tap Build.
- No compiler needed on the phone; generation is pure text + PNGs.
- Two install modes:
- **Home mode (default, no root)**: wrapper files live under `$HOME/.local/...`, uninstall by deleting files.
- **RPM mode (export)**: same artefacts packaged as a noarch RPM for distribution / system install.

## Why home mode is uninstallable

Sailfish OS reads desktop entries and icons from the user's home, not only from `/usr/share`:

| Artefact         | RPM mode (system)                          | Home mode (no root)                                    |
| ---------------- | ------------------------------------------ | ------------------------------------------------------- |
| Desktop file     | `/usr/share/applications/harbour-<id>.desktop` | `~/.local/share/applications/harbour-<id>.desktop`     |
| Launcher icon    | `/usr/share/icons/hicolor/86x86/apps/...`  | `~/.local/share/icons/hicolor/86x86/apps/...`           |
| Push/cover icons | `108x108` (and `172x172` cover)            | same, under `~/.local/share/icons/hicolor/...`          |
| QML app files    | `/usr/share/harbour-<id>/qml/`             | `~/.local/share/harbour-<id>/qml/` (loaded by runner, see below) |
| Data / cookies   | `~/.local/share/harbour-<id>/`             | same                                                    |

Uninstall in home mode = delete the four entries above. No `rpm -e`, no root, no package DB residue. The launcher picks up the removal (in the worst case the lipstick daemon caches the entry until next start; the builder offers a "Remove" action that deletes all files and reports success).

**Caveat: how the QML actually runs.** In home mode there is no `/usr/bin/harbour-<id>` binary, so the wrapper cannot be launched as its own process from a bare desktop file. Two workable patterns:

1. **Shared runner (recommended).** One RPM-installed helper app, `harbour-wrapper-runner`, installed once. Its `Exec` line takes the wrapper id as an argument (`Exec=harbour-wrapper-runner %1` or via `-args`), and it `Loader`s the per-wrapper QML from `~/.local/share/harbour-<id>/qml/`. Desktop files in home mode point at the runner. Sandbox permissions are the runner's (Internet, WebView, Audio, Pictures, Videos, Downloads), so all wrappers share one sandbox, which is acceptable for web wrappers and matches what the browser itself does.
2. **Filesystem-permission generator (fallback).** If a fully self-contained wrapper is preferred, the RPM mode stays as today and home mode is offered only with the runner.

## Phase 1: site metadata + favicon

1. User enters a URL; app fetches the page (permissions allow this).
2. Parse `<title>` for a default wrapper title; derive `id` from the domain (lowercase alphanumerics, editable).
3. Favicon discovery, in order:
- `<link rel="apple-touch-icon">` / `rel="icon"` / `rel="shortcut icon"` (prefer the largest size declared);
- fallback `/favicon.ico`;
- fallback: plain coloured circle with the site's first letter (current make-wrapper behaviour).
4. Convert the icon: decode `.ico` (multi-size: pick 64+), PNG or JPEG as-is; scale/letterbox onto the coloured circle background at 86x86, 108x108, 172x172.
5. Derive the `domains` list: the site's host plus its apex domain; user can add CDN hosts (suggest one level of common guesses, e.g. `cdn.<domain>`, `<brand>static.com`).

## Phase 2: form + JSON

A Silica form pre-filled from Phase 1, mapped 1:1 to the existing config schema:

```json
{
    "id": "mysite",
        "title": "My Site",
        "url": "https://example.com/",
        "ua": "mobile",
        "domains": ["example.com", "examplecdn.net"],
        "color": "#3366cc"
}
```

Extra keys supported by the generator (zoom, microphone, etc.) exposed under an "Advanced" expander. The JSON is the single source of truth: the builder edits a JSON document, and all artefact generation goes through the same `make-wrapper.js` logic, ported to a JS/QML module embedded in the builder (keep the Node CLI for CI and power users).

## Phase 3: generation

Output for wrapper `<id>` (both modes produce the same tree):

    ```
    build/<id>/
    ├── qml/
    │   ├── harbour-<id>.qml        # ApplicationWindow + WebView page
    │   ├── pages/WebViewPage.qml   # UA, zoom, domain handling
    │   └── cover/CoverPage.qml     # reload / home actions
    ├── desktop/harbour-<id>.desktop
    ├── icons/{86x86,108x108,172x172}/harbour-<id>.png
    ├── config.json                 # copy of the wrapper JSON
    └── rpm/harbour-<id>.spec       # for RPM mode
    ```

## Phase 4: install / uninstall

    - **Home mode install**: copy the tree into the `~/.local` locations above; done. No prompts, no root.
    - **RPM mode install**: `rpmbuild -bb --define "_sourcedir <dir>" rpm/harbour-<id>.spec` then `pkcon install-local <rpm>` (user confirms via Store, or `sudo rpm -Uvh` in terminal for those who prefer). The builder shells out only in this mode, and can degrade to "here are the commands to run" if sandboxing blocks `rpmbuild`.
    - **Uninstall**:
    - Home mode: delete the four entries above. Always available.
    - RPM mode: `rpm -e harbour-<id>` via the same privileged path as install.
    - The builder's front page lists installed wrappers (scan `~/.local/share/applications` + system desktop entries with a marker comment), with per-item Remove.

## Phase 5: management niceties (later)

    - Edit an installed wrapper: reload its `config.json` back into the form.
    - Update icon / refresh metadata.
    - Export wrapper JSON for sharing; "Install from JSON" (import a friend's wrapper config, icon re-fetched at install time).
    - Per-wrapper UA override at runtime from the pulley menu.

## Milestones

    1. M1: favicon fetch + convert + circle composite (pure JS, testable on desktop).
    2. M2: generator ported into the app; form → JSON → file tree.
    3. M3: runner app + home-mode install/uninstall. This is the first end-to-end usable release.
    4. M4: RPM export mode + wrapper list/remove screen.
    5. M5: import/export, runtime UA toggle.

## Open questions

    - Does the current lipstick launcher require a restart to notice new `~/.local/share/applications` entries on the target SFOS version? (Test on 4.5 / 5.x; if restart is needed, surface it in the UI.)
    - Confirm the runner can pass the wrapper id through to QML (`QML scene args` / `Qt.application.arguments`) and that `Loader` on a home-dir path is allowed by Sailjail for the runner's own data dir (if not, use an XDG dir the runner owns, e.g. keep QML under `~/.local/share/harbour-wrapper-runner/wrappers/<id>/` instead).
    - Icon licensing: keep the "plain coloured circle + letter" default unless the user explicitly picks a fetched favicon (same stance as the current README disclaimer).

## Runner status and known limitations (2026-12-14)

The shared runner exists (`runner/`, `webwrapper-home.py`, `build-runner.sh`) and is QML-only
for now. Findings on SFOS 5.2:

- **Sandbox:** a home desktop file can't declare its own Sailjail permissions. It launches
  `sailjail -p harbour-wrapperrunner.desktop ...`, and sailjail only allows a command that matches
  that desktop file's `Exec` template, so the runner's `Exec` ends in `%U` to accept the wrapper id.
- **Separate logins per wrapper:** solved without C++. Before importing Sailfish.WebView, the
  runner sets `Qt.application.name = "harbour-wrapperrunner/<id>"`, so each wrapper's Gecko profile
  is `~/.cache/harbour-wrapperrunner/harbour-wrapperrunner/<id>/.mozilla` (inside the sandbox).
- **Launcher icons and covers:** lipstick links a window to a launcher icon by scoring each
  desktop file's `Exec` against the window process's `/proc/<pid>/cmdline`: split on whitespace,
  skip `invoker`/`sailjail`/`sailfish-qml` and their options (and the token after `-p`/`-a`), skip
  tokens of 2 characters or less, and add the length of every other token equal to an argument
  (or its basename). A window gets the best-scoring icon; tapping an icon switches to the
  best-scoring window with a score above 0, otherwise launches. All wrappers run as
  `sailfish-qml harbour-wrapperrunner ...`, so home entries use
  `invoker ... sailjail ... sailfish-qml "harbour-wrapperrunner" harbour-wrapperrunner-<id>`:
  the unique last token matches only that wrapper's window, the quoted shared token never
  matches (lipstick keeps the quotes), and the explicit `invoker` has no `--single-instance`
  (its lock is named after the runner, so it allowed only one wrapper at a time). Known side
  effect: tapping the runner's own "Web wrappers" icon while a wrapper runs switches to that
  wrapper (its plain `harbour-wrapperrunner` token matches every wrapper window).
  Lipstick caches an icon's `Exec` while its desktop file exists; rewriting the file doesn't
  refresh it. `webwrapper-home add --force` therefore deletes a changed entry, waits 3 s, and
  writes it again.
- **Popups / "Sign in with Google" don't work (open).** Sites like claude.ai open the login in a
  popup (`window.open`) and wait for it to report back through `window.opener`. A QML WebView only
  gets `openUrlInNewWindow(url)`; the runner loads that URL in the main view, `window.open` returns
  nothing usable, and the login fails ("There was an error logging you in"). The same limitation
  applies to make-wrapper.js wrappers. BGA works around it with `homeAfter` (go to the start page
  after the OAuth return page), which only helps when the return page sets the session cookie
  itself. Email/code logins work.
  **Fix (not done, needs C++):** a small compiled runner that registers a `QMozViewCreator`
  (`QMozContext::setViewCreator`) and opens each popup as a second WebView page with
  `parentId`/`parentBrowsingContext` set, as sailfish-browser does. Then `window.opener` works and
  the popup can be closed when the site calls `window.close()`. Cost: arch-specific RPM built with
  sfdk instead of noarch; still one root install, home wrappers stay root-free.

### Add from URL (runner 0.2.0)

- Web wrappers → pull down → **Add from URL**: fetches the page (following redirects by hand: Qt's XHR
  doesn't), reads title / `og:site_name` / `application-name`, `theme-color`, the web manifest,
  `apple-touch-icon`, `icon` links plus `/apple-touch-icon.png` and `/favicon.ico`, and suggests id
  and domains (site apex + asset hosts with the same brand, e.g. `claude.ai` + `anthropic.com`).
- Icons are composed on a 256×256 Canvas into Sailfish-style circles: maskable icons fill the
  circle, square tiles get their edge colour as background, transparent glyphs are centred on the
  theme colour/white/dark (picked for contrast), plus a letter icon fallback. The best is picked by
  resolution and kind; look-alike duplicates are hidden. Qt 5.6 limits: `putImageData` edits and
  `destination-in` don't work, so the circle mask is `createPattern(imageData)` + an arc fill;
  Canvas only paints while the display is on.
- The sandbox gets `~/.local/share/applications` read-write from
  `/etc/sailjail/permissions/harbour-wrapperrunner.profile` (same rule as sailfish-browser's
  "add to app grid"). QML can write files (XHR PUT) but not delete them, so removing a wrapper in
  the GUI empties its files; `webwrapper-home` deletes such leftovers.
- Layout (GUI and CLI): `~/.local/share/harbour-wrapperrunner/wrappers/<id>.json` + `<id>.png`.
  `webwrapper-home` moves wrappers from the old `wrappers/<id>/` folders on any command.
- Sites behind bot protection (Cloudflare "Just a moment", e.g. claude.ai) give no page: the name
  comes from the domain and icons from the standard paths.

### Icon and credits (runner 1.0.0~beta3)

- Runner icon: `logo/harbour-wrapperrunner.svg`, a flat browser window with a line globe on the
  pink "leaf" Sailfish base shape (86 px grid, 0.3 px edge gap, corner radius 42.7 as in Jolla's
  icon template). Redrawn after the forum's "Sailfish App Icon shapes" reminder asked for the base
  shapes, flat gradients, no pseudo-3D gloss and less blue; replaces the earlier glossy Nuvola-based
  icon, so there is no LGPL part any more. `logo/make-logo.sh` (Inkscape + ImageMagick) renders the
  PNGs, which are kept in git. The SVG is installed in `/usr/share/harbour-wrapperrunner/icons/`.
- Icons generated for sites are circles, one of the base shapes, filling the canvas.
- About page (pull-down menu): version (filled in by the spec), licence, AI credit, privacy,
  disclaimer and the software the runner is built on.
