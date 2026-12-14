<!-- AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin. -->
<!-- SPDX-License-Identifier: Unlicense -->

# Web wrappers for Sailfish OS

**1.0 beta.** Turn any website into an app on your Sailfish OS phone: type its address, pick an icon, and it
gets its own icon in the app grid, its own cover and its own logins, without root and without a
terminal.

![Web wrappers](logo/harbour-wrapperrunner-256.png)

## Features

- **Add from URL**: Web wrappers fetches the site's name, colours and icons (web manifest,
  apple-touch-icon, favicon) and turns them into round Sailfish-style launcher icons. You can
  pick another icon, edit the name, choose the mobile or desktop site, the zoom and the colour
  scheme.
- **Each site is its own app**: its own launcher icon, cover (with reload and home actions),
  cookies and logins. Several can run at once, and tapping an icon switches to the site if it
  is already open.
- **Links stay where they belong**: links to the site's own domains open in the app, all
  others open in the Sailfish browser.
- **Sandboxed**: every site runs in the runner's Sailjail sandbox (Internet, WebView, Audio,
  Microphone, Pictures, Videos, Downloads).
- **No root needed** to add or remove sites; everything lives in your home folder.

## Install

1. Settings → Untrusted software → turn on **Allow untrusted software**.
2. On the phone, open the [latest release](https://github.com/mtonkin2/sailfish-webwrappers/releases) in the browser, download the
   `.noarch.rpm` file and tap it to install.
   This also installs Python from Jolla's repository if it isn't there yet (about 50 MB).

From a terminal: `devel-su pkcon install-local harbour-wrapperrunner-*.noarch.rpm`. Plain
`rpm -U` works only when `python3-base` is already installed.

Works on Sailfish OS 5.1 and 5.2 (tested on a Jolla phone and the SDK emulator). Older versions
are untested.

## Use

- Open **Web wrappers**, pull down, choose **Add from URL**, enter an address and tap **Fetch**.
  Check the icon and name, then tap **Create**. The new app appears in the app grid.
- To remove one, tap it in Web wrappers and choose **Remove**. Its logins stay on the phone; to
  delete them too use `webwrapper-home remove ID --purge`.

Bug reports and ideas: [issues](https://github.com/mtonkin2/sailfish-webwrappers/issues).

## Known limitations

- Sign-ins that open a pop-up window (for example "Sign in with Google" on some sites) don't
  work. Signing in with e-mail and password, or a site that redirects instead of opening a
  pop-up, does.
- Sites behind bot protection (Cloudflare "Just a moment...") can't be read when adding: the
  name and icons are then guesses, which you can edit.
- Sailfish's app-grid uninstall button can't remove a single site; use Web wrappers instead.

## Command-line tools

**`webwrapper-home`** (installed with the app, needs Python) adds sites from a JSON config with
options the GUI doesn't offer (custom Gecko prefs, `homeAfter`, keepalive):

    webwrapper-home add CONFIG.json [--icon PNG] [--force]
    webwrapper-home remove ID... [--purge]     (or: remove --all [--purge])
    webwrapper-home list
    webwrapper-home run ID                     start from a terminal, log to stdout

Example config:

```json
{
    "id": "example",
    "title": "Example",
    "url": "https://example.com/",
    "ua": "mobile",
    "domains": ["example.com"],
    "color": "#3366cc"
}
```

**`webwrapper.sh`** (in this repository, not in the RPM) installs, lists and uninstalls
stand-alone wrapper apps built by `make-wrapper.js`, with a manifest so uninstall removes
exactly what was installed. It needs root (it asks with `devel-su`).

## Files

| What | Where |
| --- | --- |
| Site settings and icon | `~/.local/share/harbour-wrapperrunner/wrappers/<id>.json`, `<id>.png` |
| Launcher entry | `~/.local/share/applications/harbour-wrapperrunner-<id>.desktop` |
| Logins, cookies, cache | `~/.cache/harbour-wrapperrunner/harbour-wrapperrunner/<id>/` and the same under `~/.local/share` |
| Sandbox rules | `/etc/sailjail/permissions/harbour-wrapperrunner.profile` |

## Build

On a Linux PC with `rpmbuild`:

    ./build-runner.sh          # makes dist/harbour-wrapperrunner-<version>.noarch.rpm

The app is QML and JavaScript only, so the RPM is noarch and needs no Sailfish SDK.
`logo/make-logo.sh` regenerates the icon PNGs (needs ImageMagick 7). `Project.md` has the design
notes, including how the launcher matches windows to icons.

## Privacy

Web wrappers has no accounts, online storage, analytics or trackers: everything it keeps stays on
your phone. It only connects to the sites you add. Those sites are ordinary websites and may
store data online, set cookies and use trackers of their own, just as in a browser.

## Disclaimer

The sites you add are not part of this app, and its authors are not responsible for their
content or behaviour. Site names and icons belong to their owners. Web wrappers is provided as
is, without warranty of any kind.

## Credits

- **AI-generated**: all code and text in this repository were written by
  [Claude](https://www.anthropic.com/claude), Anthropic's AI assistant (vibe-coded);
  **Michael Tonkin** did the prompting, testing and decisions. Every source file says so in its
  header, and the logo PNGs in their metadata.
- The globe in the icon is from the Nuvola icon theme by **David Vignoni**, LGPL 2.1
  ([source](https://commons.wikimedia.org/wiki/File:Nuvola_apps_browser.svg); text in
  `logo/LGPL-2.1.txt`).
- Built on Sailfish OS & Silica, Sailfish WebView / Gecko, Qt 5, libsailfishapp, Sailjail &
  Firejail, and Python 3.

## Licence

Public domain: [The Unlicense](LICENSE). Use, copy, change, sell or share it for any purpose,
no conditions. Exception: the Nuvola globe in the icon (`logo/Nuvola_apps_browser.svg` and the
logo PNGs made from it) is by David Vignoni under the LGPL 2.1 (`logo/LGPL-2.1.txt`).
