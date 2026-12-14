#!/bin/sh
# AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
# SPDX-License-Identifier: Unlicense
# Builds the runner: icons, then the noarch RPM in dist/. Run on a PC with python3 and rpmbuild.
set -eu
cd "$(dirname "$(readlink -f "$0")")"
# Logo (made by logo/make-logo.sh) and its source
for s in 86 108 128 172 256; do
    mkdir -p runner/icons/${s}x${s}
    cp logo/harbour-wrapperrunner-$s.png runner/icons/${s}x${s}/harbour-wrapperrunner.png
done
cp logo/harbour-wrapperrunner.svg runner/icons/
cp webwrapper-home.py runner/webwrapper-home.py
cp LICENSE runner/LICENSE
top=$(mktemp -d)
rpmbuild -bb --quiet --define "_topdir $top" --define "_sourcedir $PWD/runner" runner/rpm/harbour-wrapperrunner.spec
mkdir -p dist
cp "$top"/RPMS/noarch/*.rpm dist/
rm -rf "$top" runner/webwrapper-home.py runner/LICENSE runner/icons
ls dist/
