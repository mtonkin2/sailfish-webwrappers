# -*- mode: sh -*-
# AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
# SPDX-License-Identifier: Unlicense
# Lets "Add from URL" create and remove the wrappers' launcher icons
# (same rule sailfish-browser uses for "Add to app grid").
mkdir ${HOME}/.local/share/applications
read-write ${HOME}/.local/share/applications
# Stop Base.permission from making the dir read-only
ignore read-only ${HOME}/.local/share/applications

# Folder for the wrappers: QML can write files but not create folders, and on a
# fresh install nothing else has made it yet
mkdir ${HOME}/.local/share/harbour-wrapperrunner/wrappers
