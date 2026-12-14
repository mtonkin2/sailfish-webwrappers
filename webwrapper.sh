#!/bin/bash
# AI-Generated: written by Claude (Anthropic); prompting by Michael Tonkin.
# SPDX-License-Identifier: Unlicense
# webwrapper.sh - install, uninstall and list Sailfish OS web wrappers built by make-wrapper.js,
# without rpm/rpm-build. Same file layout as the generated RPM spec, plus a manifest of every file
# and directory it created, so uninstall removes exactly that and nothing else.
#
#   webwrapper.sh install DIR [--force]   DIR = make-wrapper.js output, e.g. build/bgafish
#   webwrapper.sh uninstall ID [--purge]  ID  = bgafish or harbour-bgafish
#   webwrapper.sh list
#
# install/uninstall need root and ask for it with devel-su. Run them as your normal user (not as
# root) so --purge removes the data from your home, not root's.
#
# Testing without root: WW_DESTDIR=/tmp/stage webwrapper.sh ...  puts all system files under
# /tmp/stage instead of / and skips devel-su.
set -eu
umask 022   # devel-su runs with 002; installed files must not be group-writable

SELF=$(readlink -f "$0")
D=${WW_DESTDIR:-}
D=${D%/}
SHARE=$D/usr/share
APPS=$SHARE/applications
HICOLOR=$SHARE/icons/hicolor
STATE=$D/var/lib/webwrappers

die()  { echo "webwrapper: $*" >&2; exit 1; }
warn() { echo "webwrapper: warning: $*" >&2; }

usage() {
    sed -n '2,15s/^# \{0,1\}//p' "$SELF"
    exit "${1:-0}"
}

# harbour-<id>, the same id rule as make-wrapper.js. This name ends up in rm -rf paths, so be strict.
app_name() {
    local n=${1#harbour-}
    [[ $n =~ ^[a-z0-9]+$ ]] || die "invalid wrapper id '$1' (lowercase letters and digits only)"
    echo "harbour-$n"
}

need_root() {   # re-run this script as root with the same arguments
    [ -n "$D" ] && return 0
    [ "$(id -u)" -eq 0 ] && return 0
    command -v devel-su >/dev/null || die "need root, and devel-su is missing (enable developer mode)"
    echo "Root needed: devel-su asks for your developer-mode password."
    devel-su "$SELF" "$@"
}

is_root_ctx() { [ -n "$D" ] || [ "$(id -u)" -eq 0 ]; }

rpm_owned() {
    command -v rpm >/dev/null || return 1
    rpm -q "$1" >/dev/null 2>&1
}

# Check a make-wrapper.js output directory. Sets SRC and N.
check_src() {
    [ -d "$1" ] || die "not a directory: $1"
    SRC=$(readlink -f "$1")
    local desk
    desk=$(cd "$SRC" && ls harbour-*.desktop 2>/dev/null) || true
    [ -n "$desk" ] || die "$SRC: no harbour-<id>.desktop (is this a make-wrapper.js build directory?)"
    [ "$(echo "$desk" | wc -l)" -eq 1 ] || die "$SRC: more than one .desktop file"
    N=$(app_name "${desk%.desktop}")
    [ -f "$SRC/qml/$N.qml" ] || die "$SRC: missing qml/$N.qml"
    [ -d "$SRC/icons" ] || die "$SRC: missing icons/"
    # Only plain files and directories get copied as root: no symlinks, devices, fifos.
    local odd
    odd=$(find "$SRC/qml" "$SRC/icons" "$SRC/$desk" ! -type f ! -type d | head -n 3)
    [ -z "$odd" ] || die "$SRC: refusing special files/symlinks: $odd"
    grep -Eq "^Exec=.*sailfish-qml $N( |\$)" "$SRC/$desk" ||
        warn "$desk Exec line does not run 'sailfish-qml $N'"
    ls "$SRC"/icons/*x*/"$N.png" >/dev/null 2>&1 || die "$SRC: no icons/<size>/$N.png"
}

manifest_of() { echo "$STATE/$1.manifest"; }

# Paths a manifest may name. Guards uninstall against a damaged manifest.
allowed_path() {   # $1 = path, $2 = app name
    case $1 in
        "$SHARE/$2" | "$APPS/$2.desktop") return 0 ;;
        "$HICOLOR"/*x*/apps/"$2.png" | "$HICOLOR"/*x* | "$HICOLOR"/*x*/apps) return 0 ;;
    esac
    return 1
}

# Remove what a manifest lists. Lines: "file PATH", "tree PATH" (whole dir we own), "dir PATH"
# (a dir we created; removed only if empty).
remove_manifest() {   # $1 = app name
    local m kind path
    m=$(manifest_of "$1")
    [ -f "$m" ] || return 0
    while read -r kind path; do
        case $kind in file|tree) ;; *) continue ;; esac
        allowed_path "$path" "$1" || { warn "skipping unexpected path in manifest: $path"; continue; }
        if [ "$kind" = tree ]; then rm -rf -- "$path"; else rm -f -- "$path"; fi
    done < "$m"
    # created dirs, deepest first
    grep '^dir ' "$m" | cut -d' ' -f2- | sort -r | while read -r path; do
        allowed_path "$path" "$1" && rmdir -- "$path" 2>/dev/null || true
    done
    rm -f -- "$m"
}

mkdir_rec() {   # mkdir -p, recording each directory it creates in the manifest ($M)
    local p=$1 missing=()
    while [ ! -d "$p" ]; do missing=("$p" "${missing[@]}"); p=$(dirname "$p"); done
    for p in "${missing[@]}"; do mkdir -m 755 "$p"; echo "dir $p" >> "$M"; done
}

put() {   # put SRC DEST: copy one file as root-owned 0644, record it
    mkdir_rec "$(dirname "$2")"
    cp -f "$1" "$2"
    chmod 644 "$2"
    [ -n "$D" ] || chown root:root "$2"
    echo "file $2" >> "$M"
}

cmd_install() {
    local dir="" force=0
    for a in "$@"; do
        case $a in
            --force) force=1 ;;
            -*) die "unknown option $a" ;;
            *) [ -z "$dir" ] || die "one directory only"; dir=$a ;;
        esac
    done
    [ -n "$dir" ] || usage 1
    check_src "$dir"
    rpm_owned "$N" && die "$N is installed as an RPM; remove it with 'rpm -e $N' first"

    M=$(manifest_of "$N")
    if [ ! -f "$M" ] && [ $force -eq 0 ]; then
        for p in "$SHARE/$N" "$APPS/$N.desktop"; do
            [ -e "$p" ] && die "$p exists but was not installed by this tool. Use --force to replace it (e.g. an install-<id>.sh install)."
        done
    fi

    if ! is_root_ctx; then
        if [ $force -eq 1 ]; then need_root install "$SRC" --force; else need_root install "$SRC"; fi
        return
    fi

    local version
    version=$(sed -n 's/^Version:[[:space:]]*//p' "$SRC/rpm/$N.spec" 2>/dev/null | head -n 1)

    # Replace an earlier install: by its manifest, or (--force) the known layout.
    remove_manifest "$N"
    if [ $force -eq 1 ]; then
        rm -rf -- "${SHARE:?}/$N"
        rm -f -- "$APPS/$N.desktop" "$HICOLOR"/*x*/apps/"$N.png"
    fi

    mkdir -p "$STATE"   # shared by all wrappers, not recorded
    chmod 755 "$STATE"
    : > "$M"
    {
        echo "# webwrapper manifest: $N"
        echo "# version ${version:-unknown}"
        echo "# source $SRC"
        echo "# installed $(date '+%Y-%m-%d %H:%M:%S')"
    } >> "$M"

    # /usr/share/harbour-<id>/{qml,icons}: the whole tree is ours
    mkdir_rec "$SHARE"
    mkdir -m 755 "$SHARE/$N"
    echo "tree $SHARE/$N" >> "$M"
    cp -r "$SRC/qml" "$SRC/icons" "$SHARE/$N/"
    [ -n "$D" ] || chown -R root:root "$SHARE/$N"
    find "$SHARE/$N" -type d -exec chmod 755 {} +
    find "$SHARE/$N" -type f -exec chmod 644 {} +

    put "$SRC/$N.desktop" "$APPS/$N.desktop"

    local f size
    for f in "$SRC"/icons/*x*/"$N.png"; do
        size=$(basename "$(dirname "$f")")
        put "$f" "$HICOLOR/$size/apps/$N.png"
    done

    if [ -z "$D" ] && command -v update-desktop-database >/dev/null; then
        update-desktop-database -q "$APPS" 2>/dev/null || true
    fi
    echo "Installed $N ${version:-}. Remove with: $(basename "$SELF") uninstall ${N#harbour-}"
}

cmd_uninstall() {
    local id="" purge=0
    for a in "$@"; do
        case $a in
            --purge) purge=1 ;;
            -*) die "unknown option $a" ;;
            *) [ -z "$id" ] || die "one id only"; id=$a ;;
        esac
    done
    [ -n "$id" ] || usage 1
    N=$(app_name "$id")
    local M
    M=$(manifest_of "$N")

    if [ -f "$M" ]; then
        if is_root_ctx; then
            remove_manifest "$N"
            [ -n "$D" ] || ! command -v update-desktop-database >/dev/null ||
                update-desktop-database -q "$APPS" 2>/dev/null || true
            echo "Removed $N."
        else
            need_root uninstall "$N"   # system part only; purge below runs as you
        fi
    elif rpm_owned "$N"; then
        die "$N was installed as an RPM; use 'rpm -e $N'"
    elif [ $purge -eq 0 ]; then
        die "$N is not installed by this tool (no $M)"
    fi

    # Per-user data (logins, cookies, cache). Never as root via devel-su: that would be root's home.
    if [ $purge -eq 1 ]; then
        if [ "$(id -u)" -eq 0 ] && [ -z "$D" ]; then
            warn "running as root: not touching user data; rerun --purge as your normal user"
        else
            rm -rf -- "${HOME:?}/.local/share/$N" "$HOME/.cache/$N" "$HOME/.config/$N"
            echo "Deleted $N data in ~/.local/share, ~/.cache and ~/.config."
        fi
    elif [ "$(id -u)" -ne 0 ]; then
        local left="" p
        for p in "$HOME/.local/share/$N" "$HOME/.cache/$N" "$HOME/.config/$N"; do
            [ -e "$p" ] && left="$left ${p/#$HOME/\~}"
        done
        [ -z "$left" ] || echo "Logins/cookies kept in:$left (remove with: uninstall ${N#harbour-} --purge)"
    fi
}

cmd_list() {
    local m n v s missing kind path any=0
    for m in "$STATE"/*.manifest; do
        [ -f "$m" ] || continue
        any=1
        n=$(basename "$m" .manifest)
        v=$(sed -n 's/^# version //p' "$m")
        s=$(sed -n 's/^# source //p' "$m")
        missing=0
        while read -r kind path; do
            case $kind in file|tree) [ -e "$path" ] || missing=$((missing + 1)) ;; esac
        done < "$m"
        printf '%-28s %-10s %s%s\n' "$n" "$v" "$s" \
            "$([ $missing -eq 0 ] || echo "  [$missing file(s) missing: reinstall]")"
    done
    [ $any -eq 1 ] || echo "No wrappers installed by this tool."
}

[ $# -ge 1 ] || usage 1
cmd=$1; shift
case $cmd in
    install)   cmd_install "$@" ;;
    uninstall|remove) cmd_uninstall "$@" ;;
    list)      cmd_list ;;
    -h|--help|help) usage 0 ;;
    *) usage 1 ;;
esac
