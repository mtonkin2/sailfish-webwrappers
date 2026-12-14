# -*- mode: sh -*-
# Lets "Add from URL" create and remove the wrappers' launcher icons
# (same rule sailfish-browser uses for "Add to app grid").
mkdir ${HOME}/.local/share/applications
read-write ${HOME}/.local/share/applications
# Stop Base.permission from making the dir read-only
ignore read-only ${HOME}/.local/share/applications
