# AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
# SPDX-License-Identifier: Unlicense
Name:       harbour-wrapperrunner
Version:    1.0.0~beta3
Release:    1
Summary:    Shared runner for Sailfish OS web wrappers kept in the user's home
License:    Unlicense
URL:        https://github.com/mtonkin2/sailfish-webwrappers
BuildArch:  noarch
Requires:   libsailfishapp-launcher
Requires:   sailfishsilica-qt5
Requires:   sailfish-components-webview-qt5
Requires:   qt5-qtdeclarative-import-folderlistmodel
Requires:   sailjail
Requires:   python3-base
AutoReqProv: no

# QML, PNG, a desktop file and a Python script: nothing to strip, compile or mangle
%global __os_install_post %{nil}
%global debug_package %{nil}
# gzip payload: works with any Sailfish OS rpm
%global _binary_payload w9.gzdio

%description
Runs web wrappers (make-wrapper.js configs) added per user with webwrapper-home, without root.
Each wrapper gets its own launcher icon and its own cookie/login store; all share this app's
Sailjail sandbox.

%install
mkdir -p %{buildroot}%{_datadir}/%{name}
cp -r %{_sourcedir}/qml %{_sourcedir}/icons %{buildroot}%{_datadir}/%{name}/
sed -i 's/@VERSION@/%{version}/' %{buildroot}%{_datadir}/%{name}/qml/AboutPage.qml
install -D -m 644 %{_sourcedir}/%{name}.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
for s in 86 108 128 172; do
    install -D -m 644 %{_sourcedir}/icons/${s}x${s}/%{name}.png \
        %{buildroot}%{_datadir}/icons/hicolor/${s}x${s}/apps/%{name}.png
done
install -m 644 %{_sourcedir}/LICENSE %{buildroot}%{_datadir}/%{name}/LICENSE
install -D -m 755 %{_sourcedir}/webwrapper-home.py %{buildroot}%{_bindir}/webwrapper-home
install -D -m 644 %{_sourcedir}/sailjail/%{name}.profile \
    %{buildroot}%{_sysconfdir}/sailjail/permissions/%{name}.profile

%files
%defattr(-,root,root,-)
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
%{_bindir}/webwrapper-home
%config %{_sysconfdir}/sailjail/permissions/%{name}.profile

%changelog
* Mon Dec 14 2026 webwrappers - 1.0.0~beta3-1
- New flat icon in a Sailfish OS base shape (pink leaf); the Nuvola artwork is gone, so the
  whole app is public domain.

* Mon Dec 14 2026 webwrappers - 1.0.0~beta2-1
- Now public domain (The Unlicense). Every file labelled AI-generated (Claude, prompting by
  Michael Tonkin).
- Links to the GitHub repository (About, README, spec URL).

* Mon Dec 14 2026 webwrappers - 1.0.0~beta1-1
- First public beta. README and licence text included.

* Mon Dec 14 2026 webwrappers - 0.2.5-1
- About: made with Claude, privacy note, disclaimer; fixed the licence link.

* Mon Dec 14 2026 webwrappers - 0.2.4-1
- Add from URL: clearer message when a site gives no answer at all.

* Mon Dec 14 2026 webwrappers - 0.2.3-1
- Add from URL: say when a site can't be fetched, with the HTTP error code.

* Mon Dec 14 2026 webwrappers - 0.2.2-1
- Sailjail profile creates the wrappers folder: "Add from URL" failed on a fresh install.

* Mon Dec 14 2026 webwrappers - 0.2.1-1
- New icon: app window with the Nuvola globe (David Vignoni, LGPL 2.1).
- About page with credits.

* Mon Dec 14 2026 webwrappers - 0.2.0-1
- "Add from URL" page: fetches the site's name and icons and makes round launcher icons.
- Sailjail profile so the runner can write launcher entries.
- Flat wrapper layout (wrappers/<id>.json + <id>.png), shared with webwrapper-home.
* Mon Dec 14 2026 webwrappers - 0.1.2-1
- webwrapper-home: launcher entries that lipstick matches to the right window; refresh changed entries.

* Mon Dec 14 2026 webwrappers - 0.1.1-1
- Accept harbour-wrapperrunner-<id> as the wrapper argument (lipstick window matching).

* Mon Dec 14 2026 webwrappers - 0.1.0-1
- First version: shared runner, per-wrapper profiles, webwrapper-home CLI.
