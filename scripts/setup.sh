# shellcheck shell=sh
# Finds out what the shell still needs on this machine, explains it, and offers to install it.
# `run` sources this file and sets $root, the directory of the checkout.
#
# Whether something is missing is found out by loading it. The distribution only decides which
# commands install it. Nothing is installed without a yes, and nothing is asked without a terminal.

min_version=0.3.2

# --- Output ---

# Prints a paragraph, indented by $1.
para() {
    printf '%s\n' "$2" | fold -s -w $((78 - ${#1})) | sed "s/^/$1/; s/ *\$//"
}

show_commands() {
    printf '\n'
    printf '%s\n' "$1" | sed 's/^/    /'
    printf '\n'
}

can_ask() { [ -t 0 ] && [ -t 1 ]; }

ask() {
    can_ask || return 1
    printf '%s [y/N] ' "$1"
    read -r answer || { printf '\n'; return 1; }
    case $answer in
        [Yy]|[Yy][Ee][Ss]) return 0 ;;
        *) return 1 ;;
    esac
}

# Shows commands and runs exactly those after a yes. Returns 1 if they didn't run, 2 if they failed.
offer() {
    show_commands "$1"
    if [ "$can_install" = no ]; then
        [ -z "$manual_reason" ] || para '  ' "$manual_reason"
        return 1
    fi
    ask "$2" || return 1
    printf '\n'
    if sh -ec "$1"; then
        printf '\n'
    else
        printf '\nThat failed. The output above says why.\n'
        return 2
    fi
}

quote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# --- The distribution ---

os_release() {
    for file in /etc/os-release /usr/lib/os-release; do
        [ -r "$file" ] || continue
        # shellcheck disable=SC1090
        (set +eu; . "$file"; eval "printf '%s' \"\${$1:-}\"")
        return
    done
}

# Sets `family`, which picks the commands, and whether `run` can use them itself.
detect_distro() {
    distro_id=$(os_release ID)
    distro_name=$(os_release PRETTY_NAME)
    distro_name=${distro_name:-this system}
    ubuntu_codename=$(os_release UBUNTU_CODENAME)
    debian_codename=$(os_release DEBIAN_CODENAME)
    debian_codename=${debian_codename:-$(os_release VERSION_CODENAME)}

    family=other
    # The name of the closest relative comes first in ID_LIKE.
    for id in $distro_id $(os_release ID_LIKE); do
        case $id in
            # They call themselves like Fedora, but its packages of Quickshell aren't for them.
            rhel|centos|rocky|almalinux|ol) [ "$id" != "$distro_id" ] || break ;;
            arch|cachyos) family=arch ;;
            fedora|ubuntu|debian|void|alpine|gentoo|nixos) family=$id ;;
            opensuse-tumbleweed|opensuse-slowroll|opensuse-leap) family=suse ;;
        esac
        [ "$family" = other ] || break
    done
    if [ "$family" = debian ] && [ -n "$ubuntu_codename" ]; then family=ubuntu; fi

    can_install=yes
    manual_reason=
    case $family in
        alpine|gentoo|other) can_install=no ;;
    esac

    if [ "$(id -u)" = 0 ]; then sudo=
    elif command -v sudo >/dev/null 2>&1; then sudo='sudo '
    elif command -v doas >/dev/null 2>&1; then sudo='doas '
    else
        sudo='sudo '
        if [ "$family" != nixos ] && [ "$can_install" = yes ]; then
            can_install=no
            manual_reason="This needs root, but there is no sudo or doas here to get it with. Run it as root, without the word \"sudo\"."
        fi
    fi

    image_based=no
    if [ -e /run/ostree-booted ]; then
        image_based=ostree
        can_install=no
        manual_reason="This system is an image that packages are layered onto, so it takes a restart before they are there."
    elif [ "$distro_id" = steamos ] || command -v transactional-update >/dev/null 2>&1; then
        image_based=yes
        can_install=no
        manual_reason="The system partition is read-only here. The packages are the right ones, but see your distribution's documentation for how to add them."
    fi
}

# Prints the commands that install the given packages.
install_commands() {
    case $family in
        arch) printf '%s' "${sudo}pacman -S --needed $*" ;;
        fedora)
            if [ "$image_based" = ostree ]; then printf '%s' "rpm-ostree install $*"
            else printf '%s' "${sudo}dnf install $*"; fi
            ;;
        ubuntu|debian) printf '%s' "${sudo}apt install $*" ;;
        suse) printf '%s' "${sudo}zypper install $*" ;;
        void) printf '%s' "${sudo}xbps-install -S $*" ;;
        alpine) printf '%s' "${sudo}apk add $*" ;;
        gentoo) printf '%s' "${sudo}emerge --ask $*" ;;
        nixos) printf '%s' "nix --extra-experimental-features 'nix-command flakes' profile install $*" ;;
    esac
}

# --- The parts ---

# Sets `title` and `text`, which says what the part is for.
describe() {
    case $1 in
        quickshell)
            title="Quickshell $min_version or newer"
            text="The program that runs this configuration. It draws the windows and talks to the compositor." ;;
        build)
            title="A complete build of Quickshell"
            text="Quickshell can be built without some of its modules, but the shell loads all of these: $missing_build. Use a build that has them." ;;
        qml)
            title="Qt Quick modules"
            text="The buttons, layouts, dialogs, shapes, and effects that every window here is made of. Your distribution packages them separately from Quickshell." ;;
        multimedia)
            title="Qt Multimedia"
            text="Plays sounds and video. The desktop's widgets are built on it, so without it only the regular window opens." ;;
        svg)
            title="Qt SVG"
            text="Draws the icons in the bars and panels. Without it they are blank." ;;
        imageformats)
            title="Qt Image Formats"
            text="Opens wallpapers in WebP and TIFF. JPEG and PNG work without it." ;;
        sqlite)
            title="SQLite for Qt"
            text="Finds your itch.io and Lutris games in the launcher. Both keep them in SQLite databases." ;;
        quick3d)
            title="Qt Quick 3D"
            text="Draws your 3D wallpaper, models3d/BitterMajesty.qml. Without it you get the picture." ;;
        cava)
            title="Cava"
            text="Turns what is playing into the audio visualizer along the edges of the screen." ;;
        python)
            title="Python 3 with dbus-python and PyGObject"
            text="Joins hidden Wi-Fi networks, starts hotspots, and asks for Bluetooth PINs in the shell. Also connects to Wi-Fi through iwd or ConnMan, if you use one of those instead of NetworkManager." ;;
        nmeditor)
            title="nm-connection-editor"
            text="Opens when you edit a network profile. The shell itself only lists and switches them." ;;
        logind)
            title="busctl, dbus-monitor, and systemd-inhibit"
            text="Lock the screen before sleep and on \"loginctl lock-session\", and show an alert when a timer or event is due. Locking by keybind works without them." ;;
        pipewire)
            title="PipeWire, running"
            text="The sound server that the volume controls and the visualizer use. Without it they do nothing, even if sound works through something else." ;;
        nixlock)
            title="A lock screen that can check your password"
            text="Quickshell from Nix can't do that outside NixOS: it rejects the right password too, so the shell refuses to lock the screen. Use your distribution's Quickshell instead." ;;
    esac
}

# Prints the packages that have the part. Nothing, if there are none to install.
packages() {
    case $family:$1 in
        arch:quickshell) printf 'quickshell' ;;
        arch:qml) printf 'qt6-declarative' ;;
        # Named so that pacman doesn't ask which backend to use.
        arch:multimedia) printf 'qt6-multimedia qt6-multimedia-ffmpeg' ;;
        arch:svg) printf 'qt6-svg' ;;
        arch:imageformats) printf 'qt6-imageformats' ;;
        arch:sqlite) printf 'qt6-base' ;;
        arch:quick3d) printf 'qt6-quick3d' ;;
        arch:python) printf 'python-dbus python-gobject' ;;
        arch:logind) printf 'dbus' ;;

        fedora:quickshell) printf 'quickshell' ;;
        fedora:qml) printf 'qt6-qtdeclarative' ;;
        fedora:multimedia) printf 'qt6-qtmultimedia' ;;
        fedora:svg) printf 'qt6-qtsvg' ;;
        fedora:imageformats) printf 'qt6-qtimageformats' ;;
        fedora:sqlite) printf 'qt6-qtbase' ;;
        fedora:quick3d) printf 'qt6-qtquick3d' ;;
        fedora:python) printf 'python3-dbus python3-gobject' ;;
        fedora:logind) printf 'dbus-tools' ;;

        ubuntu:quickshell|debian:quickshell) printf 'quickshell' ;;
        ubuntu:qml|debian:qml) printf '%s' 'qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtquick-templates qml6-module-qtquick-shapes qml6-module-qtquick-effects qml6-module-qtquick-dialogs qml6-module-qt-labs-folderlistmodel qml6-module-qtcore' ;;
        ubuntu:multimedia|debian:multimedia) printf 'qml6-module-qtmultimedia' ;;
        ubuntu:svg|debian:svg) printf 'qt6-svg-plugins' ;;
        ubuntu:imageformats|debian:imageformats) printf 'qt6-image-formats-plugins' ;;
        ubuntu:sqlite|debian:sqlite) printf 'qml6-module-qtquick-localstorage libqt6sql6-sqlite' ;;
        ubuntu:quick3d|debian:quick3d) printf 'qml6-module-qtquick3d qml6-module-qtquick3d-helpers' ;;
        ubuntu:python|debian:python) printf 'python3-dbus python3-gi' ;;
        ubuntu:logind|debian:logind) printf 'dbus-bin' ;;

        suse:quickshell) printf 'quickshell' ;;
        suse:qml) printf 'qt6-declarative-imports' ;;
        suse:multimedia) printf 'qt6-multimedia-imports' ;;
        suse:svg) printf 'libQt6Svg6' ;;
        suse:imageformats) printf 'qt6-imageformats' ;;
        suse:sqlite) printf 'qt6-sql-sqlite' ;;
        suse:quick3d) printf 'qt6-quick3d-imports' ;;
        suse:python) printf 'python3-dbus-python python3-gobject' ;;
        suse:nmeditor) printf 'NetworkManager-connection-editor' ;;
        suse:logind) printf 'dbus-1-tools' ;;

        void:quickshell) printf 'quickshell' ;;
        void:qml) printf 'qt6-declarative' ;;
        void:multimedia) printf 'qt6-multimedia' ;;
        void:svg) printf 'qt6-svg' ;;
        void:imageformats) printf 'qt6-imageformats' ;;
        void:sqlite) printf 'qt6-plugin-sqlite' ;;
        void:quick3d) printf 'qt6-quick3d' ;;
        void:python) printf 'python3-dbus python3-gobject' ;;
        void:nmeditor) printf 'network-manager-applet' ;;

        alpine:qml) printf 'qt6-qtdeclarative' ;;
        alpine:multimedia) printf 'qt6-qtmultimedia' ;;
        alpine:svg) printf 'qt6-qtsvg' ;;
        alpine:imageformats) printf 'qt6-qtimageformats' ;;
        alpine:sqlite) printf 'qt6-qtbase-sqlite' ;;
        alpine:quick3d) printf 'qt6-qtquick3d' ;;
        alpine:python) printf 'py3-dbus py3-gobject3' ;;
        alpine:nmeditor) printf 'network-manager-applet' ;;

        gentoo:quickshell) printf 'gui-apps/quickshell' ;;
        gentoo:qml) printf 'dev-qt/qtdeclarative' ;;
        gentoo:multimedia) printf 'dev-qt/qtmultimedia' ;;
        gentoo:svg) printf 'dev-qt/qtsvg' ;;
        gentoo:imageformats) printf 'dev-qt/qtimageformats' ;;
        gentoo:quick3d) printf 'dev-qt/qtquick3d' ;;
        gentoo:cava) printf 'media-sound/cava' ;;
        gentoo:python) printf 'dev-python/dbus-python dev-python/pygobject' ;;
        gentoo:nmeditor) printf 'gnome-extra/nm-applet' ;;

        # flake.nix has these. Quickshell from nixpkgs only finds the modules it was built with.
        nixos:quickshell|nixos:qml|nixos:multimedia|nixos:svg|nixos:imageformats|nixos:sqlite|nixos:quick3d)
            quote "$root#default" ;;
        nixos:python) quote "$root#python" ;;
        nixos:cava) printf 'nixpkgs#cava' ;;
        nixos:nmeditor) printf 'nixpkgs#networkmanagerapplet' ;;
        nixos:logind) printf 'nixpkgs#dbus' ;;

        alpine:cava|other:*) ;;
        *:cava) printf 'cava' ;;
        *:nmeditor) printf 'nm-connection-editor' ;;
    esac
}

# Why the command for Nix installs from the checkout, if it does so for one of the given parts.
explain_nix() {
    [ "$family" = nixos ] || return 0
    case "$(packages_of "$@") " in
        *'#default'*) para '  ' "This is Quickshell from nixpkgs, together with the Qt modules that nixpkgs leaves out of it. A module that you install separately isn't found. In a NixOS configuration, add this checkout as a flake input and use its packages.<system>.default." ;;
    esac
}

# Prints the packages of several parts, each package once.
packages_of() {
    list=' '
    for part in "$@"; do
        # The package names have no spaces in them, except a quoted path in the ones for Nix.
        names=$(packages "$part")
        if [ "$family" = nixos ]; then
            case $list in *" $names "*) ;; *) list="$list$names " ;; esac
            continue
        fi
        for name in $names; do
            case $list in *" $name "*) ;; *) list="$list$name " ;; esac
        done
    done
    list=${list# }
    printf '%s' "${list% }"
}

# --- Quickshell ---

# Whether version $1 is new enough. Yes, if it doesn't look like a version.
version_ok() {
    version=${1#*:}
    version=${version%%[!0-9.]*}
    case $version in
        [0-9]*.[0-9]*.[0-9]*) ;;
        [0-9]*.[0-9]*) version=$version.0 ;;
        *) return 0 ;;
    esac
    major=${version%%.*} rest=${version#*.}
    minor=${rest%%.*} patch=${rest#*.}
    patch=${patch%%.*}
    [ "$major" -gt 0 ] || [ "$minor" -gt 3 ] || { [ "$minor" -eq 3 ] && [ "${patch:-0}" -ge 2 ]; }
}

# Sets `qs_bin` and `qs_version`.
find_quickshell() {
    hash -r
    qs_version=
    if command -v qs >/dev/null 2>&1; then qs_bin=qs
    elif command -v quickshell >/dev/null 2>&1; then qs_bin=quickshell
    else qs_bin=; return 1
    fi
    qs_version=$("$qs_bin" --version 2>/dev/null | sed -n 's/^[Qq]uickshell \([0-9][^ ,]*\).*/\1/p') || true
}

# Whether a package source that is already set up has a new enough Quickshell.
source_ready() {
    case $family in
        ubuntu|debian)
            candidate=$(apt-cache policy quickshell 2>/dev/null | sed -n 's/^ *Candidate: *//p') ;;
        fedora)
            for file in /etc/yum.repos.d/*errornointernet*quickshell*.repo; do
                [ -e "$file" ] && return 0
            done
            candidate=$(dnf -C -q repoquery --latest-limit=1 --qf '%{version}\n' quickshell 2>/dev/null) || true ;;
        suse) grep -qs 'duxlabs-dev:/dux-repo' /etc/zypp/repos.d/*.repo; return ;;
    esac
    case $candidate in
        [0-9]*) version_ok "$candidate" ;;
        *) return 1 ;;
    esac
}

dux_text="It's run by Dux Labs, who make DankMaterialShell, another desktop shell, and not by your distribution. Packages are installed as root, so only add it if you trust them."
dux_url=https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo

# Sets `source`: "ready" if the distribution's own command works, "extra" if it takes
# `source_commands` first, "old" if its Qt can't run Quickshell, or "none". Checked 2026-12-26:
# https://repology.org/project/quickshell/versions
find_source() {
    source=ready source_commands='' source_text=''
    case $family in
        fedora)
            source_ready && return
            source=extra
            # https://bugzilla.redhat.com/show_bug.cgi?id=2464950
            if [ "$image_based" = ostree ]; then
                version=$(os_release VERSION_ID)
                source_commands="${sudo}curl -fsSL -o /etc/yum.repos.d/errornointernet-quickshell.repo https://copr.fedorainfracloud.org/coprs/errornointernet/quickshell/repo/fedora-$version/errornointernet-quickshell-fedora-$version.repo"
            else
                source_commands="${sudo}dnf copr enable errornointernet/quickshell"
            fi
            source_text="Fedora's own package is older than $min_version. This adds a COPR repository that has it. It's run by ErrorNoInternet, who also helps maintain Fedora's package, but Fedora doesn't check what is in it. Packages are installed as root, so only add it if you trust them." ;;
        ubuntu)
            source_ready && return
            case $ubuntu_codename in
                resolute|stonking)
                    source=extra
                    command -v add-apt-repository >/dev/null 2>&1 \
                        || source_commands="${sudo}apt update
${sudo}apt install software-properties-common
"
                    source_commands="$source_commands${sudo}add-apt-repository ppa:duxlabs/dux-repo"
                    source_text="Ubuntu doesn't have Quickshell $min_version. This adds a PPA that has it. $dux_text" ;;
                bionic|focal|jammy|noble) source=old ;;
                *) source=none ;;
            esac ;;
        debian)
            source_ready && return
            case $debian_codename in
                trixie)
                    source=extra
                    command -v curl >/dev/null 2>&1 || source_commands="${sudo}apt update
${sudo}apt install curl
"
                    source_commands="$source_commands${sudo}mkdir -p /etc/apt/keyrings
${sudo}curl -fsSL -o /etc/apt/keyrings/dux-repo.asc $dux_url/Debian_13/Release.key
echo 'deb [signed-by=/etc/apt/keyrings/dux-repo.asc] $dux_url/Debian_13/ /' | ${sudo}tee /etc/apt/sources.list.d/dux-repo.list"
                    source_text="Debian 13 doesn't have Quickshell $min_version. This adds a repository that has it. $dux_text" ;;
                buster|bullseye|bookworm) source=old ;;
            esac ;;
        suse)
            source_ready && return
            case $distro_id:$(os_release VERSION_ID) in
                opensuse-leap:16.0) dir=16.0 ;;
                opensuse-leap:16.1) dir=16.1 ;;
                opensuse-leap:*) source=none; return ;;
                opensuse-slowroll:*) dir=openSUSE_Slowroll ;;
                *) dir=openSUSE_Tumbleweed ;;
            esac
            source=extra
            source_commands="${sudo}zypper addrepo $dux_url/$dir/home:duxlabs-dev:dux-repo.repo
${sudo}zypper refresh"
            source_text="openSUSE doesn't have Quickshell. This adds a repository that has it. $dux_text" ;;
        alpine|gentoo|other) source=none ;;
    esac
}

# Quickshell isn't packaged there, or it takes more than one command.
print_steps() {
    case $family in
        alpine)
            para '  ' "Alpine has no package of Quickshell, so build it. One of the libraries for that, cli11, is only in Alpine's edge repository. Build it again after each update of Qt: it uses parts of Qt that change between versions."
            show_commands "${sudo}apk add git cmake samurai g++ pkgconf qt6-qtbase-dev qt6-qtbase-private-dev \\
    qt6-qtdeclarative-dev qt6-qtdeclarative-private-dev qt6-qtshadertools-dev \\
    qt6-qtwayland-dev spirv-tools jemalloc-dev pipewire-dev linux-pam-dev polkit-dev \\
    glib-dev libdrm-dev mesa-dev wayland-dev wayland-protocols vulkan-headers libxcb-dev
${sudo}apk add --repository=https://dl-cdn.alpinelinux.org/alpine/edge/community cli11
git clone --branch v$min_version --depth 1 https://github.com/quickshell-mirror/quickshell
cd quickshell
cmake -GNinja -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCRASH_HANDLER=OFF \\
    -DINSTALL_QML_PREFIX=lib/qt6/qml
cmake --build build
${sudo}cmake --install build
$(install_commands "$(packages_of qml svg multimedia)")" ;;
        gentoo)
            para '  ' "Quickshell is in GURU, the repository that Gentoo's users maintain. Qt Multimedia needs its \"qml\" flag, which is off by default."
            show_commands "${sudo}emerge --ask app-eselect/eselect-repository
${sudo}eselect repository enable guru
${sudo}emerge --sync guru
echo 'gui-apps/quickshell' | ${sudo}tee -a /etc/portage/package.accept_keywords/quickshell
echo 'dev-cpp/cpptrace' | ${sudo}tee -a /etc/portage/package.accept_keywords/quickshell
echo 'dev-qt/qtmultimedia qml' | ${sudo}tee -a /etc/portage/package.use/quickshell
$(install_commands "$(packages_of quickshell multimedia)")" ;;
        *)
            para '  ' "There are no install commands here for $distro_name. Look for these in its packages:"
            printf '\n'
            printf '    %s\n' "Quickshell $min_version or newer" \
                "Qt 6 Declarative, with Controls, Dialogs, Effects, Layouts, Shapes, and folderlistmodel" \
                "Qt 6 SVG" "Qt 6 Multimedia, with its QML module"
            printf '\n'
            para '  ' "If it has no Quickshell, you can build it, with Qt 6.6 or newer:"
            printf '    https://github.com/quickshell-mirror/quickshell/blob/v%s/BUILD.md\n\n' "$min_version" ;;
    esac
}

# Explains how to get Quickshell with the modules the shell needs, and offers to. Returns whether
# the commands ran.
offer_quickshell() {
    find_source
    case $source in
        old)
            para '  ' "$distro_name has a version of Qt that is too old: Quickshell needs Qt 6.6, and this has 6.4 or older. No package or build of Quickshell can work here until you upgrade to a newer release, such as Ubuntu 26.04 or Debian 13."
            return 1 ;;
        none) print_steps; return 1 ;;
        extra)
            para '  ' "$source_text"
            if [ "$can_install" = yes ]; then
                offer "$source_commands" 'Add this package source?' || {
                    can_ask || { say_install; show_commands "$(quickshell_commands)"; }
                    return 1
                }
            else
                show_commands "$source_commands"
            fi ;;
    esac
    say_install
    explain_nix quickshell
    offer "$(quickshell_commands)" 'Run this?'
}

say_install() {
    if [ "$source" = extra ]; then printf '  Then, to'; else printf '  To'; fi
    printf ' install Quickshell with the Qt modules that the shell uses:\n'
}

quickshell_commands() {
    names=$(packages_of quickshell qml svg multimedia)
    case $family in
        # Arch only supports installing something new along with updating the rest.
        arch) printf '%s' "${sudo}pacman -Syu --needed $names" ;;
        ubuntu|debian) printf '%s' "${sudo}apt update
$(install_commands "$names")" ;;
        *) install_commands "$names" ;;
    esac
}

# Makes sure there is a Quickshell to run, or exits.
require_quickshell() {
    if find_quickshell && version_ok "$qs_version"; then return; fi
    detect_distro
    describe quickshell
    if [ -n "$qs_bin" ]; then
        printf '%s is needed. This is %s.\n' "$title" "$qs_version"
    else
        printf '%s is needed, and not installed.\n' "$title"
    fi
    para '  ' "$text"
    printf '\n'

    if offer_quickshell; then
        if find_quickshell && version_ok "$qs_version"; then return; fi
        [ -n "$qs_bin" ] || printf '%s\n' "It ran, but there is still no qs or quickshell on PATH. You may have to log in again." >&2
    fi
    [ -n "$qs_bin" ] || exit 1
    printf 'Continuing with Quickshell %s. This configuration may not load in it.\n\n' "$qs_version"
}

# Kills what runs from this checkout on this display, whether it was started by `run`, `qs`, or
# `quickshell`. It may be frozen, so `qs kill` wouldn't work: that asks the shell to quit.
kill_running() {
    checkout=$(readlink -f "$root")
    # Quickshell tells its instances apart by the path they were started with, which may go through
    # a symlink.
    "$qs_bin" list --all --no-color 2>/dev/null | sed -n 's/^  Config path: //p' | sort -u | while IFS= read -r config; do
        case $(readlink -f "$config") in
            "$checkout/shell.qml"|"$checkout/desktop-window.qml") ;;
            *) continue ;;
        esac
        # Without --all, this lists only the ones on this display.
        for pid in $("$qs_bin" list --no-color --path "$config" 2>/dev/null | sed -n 's/^  Process ID: \([0-9][0-9]*\)$/\1/p'); do
            kill -KILL "$pid" || true
        done
    done
}

# --- Everything else ---

# Sets `missing_<part>` for what check.qml tests, to what is missing or nothing. Returns 1 if the
# test itself didn't work, which says nothing about the parts.
probe_modules() {
    scratch=$(mktemp -d) || return 1
    # Offscreen and without the session's sockets, so that this can't show or change anything.
    result=$(env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u DISPLAY -u QS_CONFIG_PATH -u QS_CONFIG_NAME \
        QT_QPA_PLATFORM=offscreen XDG_DATA_HOME="$scratch" \
        timeout 20 "$qs_bin" --no-color --path "$root/scripts/check.qml" 2>&1) || true
    rm -rf "$scratch"
    for part in build qml multimedia svg imageformats sqlite quick3d; do
        case $result in
            *"setup-check: $part ok"*) eval "missing_$part=" ;;
            *"setup-check: $part missing "*)
                names=$(printf '%s\n' "$result" | sed -n "s/.*setup-check: $part missing //p")
                eval "missing_$part=\$names" ;;
            *) return 1 ;;
        esac
    done
}

# Whether the part is there.
have() {
    case $1 in
        cava) command -v cava >/dev/null 2>&1 ;;
        nmeditor) command -v nm-connection-editor >/dev/null 2>&1 ;;
        python) python3 -c 'import dbus.service, dbus.mainloop.glib; from gi.repository import GLib' >/dev/null 2>&1 ;;
        logind)
            command -v busctl >/dev/null 2>&1 && command -v dbus-monitor >/dev/null 2>&1 \
                && command -v systemd-inhibit >/dev/null 2>&1 ;;
        pipewire) [ -S "${PIPEWIRE_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-}}/${PIPEWIRE_REMOTE:-pipewire-0}" ] ;;
        nixlock) ! uses_nix_elsewhere ;;
        *) eval "[ -z \"\$missing_$1\" ]" ;;
    esac
}

# PAM from Nix checks passwords with a program that only NixOS puts there.
uses_nix_elsewhere() {
    [ ! -e /run/wrappers/bin/unix_chkpwd ] || return 1
    case $(readlink -f "$(command -v "$qs_bin")") in
        /nix/store/*) return 0 ;;
        *) return 1 ;;
    esac
}

# Whether the part would do anything on this machine.
relevant() {
    case $1 in
        quick3d) [ -e "$root/models3d/BitterMajesty.qml" ] ;;
        nmeditor) command -v nmcli >/dev/null 2>&1 ;;
        nixlock) uses_nix_elsewhere ;;
        sqlite)
            [ -d "${XDG_CONFIG_HOME:-$HOME/.config}/itch" ] || [ -d "$HOME/.var/app/io.itch.itch" ] \
                || [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/lutris" ] || [ -d "$HOME/.var/app/net.lutris.Lutris" ] ;;
    esac
}

# What to do about a missing part that no package has.
advice() {
    case $1:$family in
        build:gentoo) printf '%s' "On Gentoo, they are USE flags of gui-apps/quickshell." ;;
        logind:*)
            command -v systemctl >/dev/null 2>&1 \
                || printf '%s' "They are part of systemd, which this system doesn't use." ;;
        pipewire:*) printf '%s' "Set it up the way your distribution describes. It may have to replace PulseAudio, so there is no command for it here." ;;
        cava:alpine) printf '%s' "Alpine only has it in the testing repository of edge." ;;
        *:other) printf '%s' "Look for it in your distribution's packages." ;;
    esac
}

# The packages of the part, if installing them helps.
useful_packages() {
    # systemd's own tools can't be added to a system without it.
    if [ "$1" = logind ] && ! { command -v busctl && command -v systemd-inhibit; } >/dev/null 2>&1; then return; fi
    packages "$1"
}

# Explains missing parts and offers to install them. Returns whether the commands ran.
offer_parts() {
    installable=
    count=0
    for part in "$@"; do
        [ -z "$(useful_packages "$part")" ] || { installable="$installable $part"; count=$((count + 1)); }
    done
    for part in "$@"; do
        describe "$part"
        printf '\n  %s\n' "$title"
        para '    ' "$text"
        note=$(advice "$part")
        [ -z "$note" ] || para '    ' "$note"
        names=$(useful_packages "$part")
        # With only one, the offer below shows the command.
        if [ -n "$names" ] && [ "$count" -gt 1 ]; then printf '      %s\n' "$(install_commands "$names")"; fi
    done
    printf '\n'
    [ -n "$installable" ] || return 1
    if [ "$count" -eq 1 ] && [ $# -eq 1 ]; then printf 'To install it:\n'
    elif [ "$count" -eq $# ]; then printf 'To install all of them:\n'
    else printf 'To install what there is a package for:\n'
    fi
    # shellcheck disable=SC2086
    explain_nix $installable
    # shellcheck disable=SC2086
    offer "$(install_commands "$(packages_of $installable)")" 'Run this?'
}

optional_parts='svg imageformats sqlite quick3d cava python nmeditor logind pipewire nixlock'

# Prints the optional parts that are missing.
missing_optional() {
    for part in $optional_parts; do
        if relevant "$part" && ! have "$part"; then printf '%s ' "$part"; fi
    done
}

# Prints the required parts that are missing. The regular window works without Qt Multimedia.
missing_required() {
    for part in build qml; do have "$part" || printf '%s ' "$part"; done
    if [ "$mode" = desktop ]; then have multimedia || printf 'multimedia '; fi
}

# Checks the parts of Qt, the programs, and the services. Exits if the shell can't start, and
# changes `mode` to "window" if only the desktop can't.
check_parts() {
    probe_modules || return 0
    detect_distro

    required=$(missing_required)
    if [ -n "$required" ]; then
        printf 'The shell needs this, and it is missing:\n'
        # shellcheck disable=SC2086
        if offer_parts $required; then
            probe_modules || return 0
            required=$(missing_required)
            [ -z "$required" ] || printf 'It ran, but something is still missing. ./run --check shows what.\n' >&2
        fi
        case $required in
            '') ;;
            'multimedia ')
                if [ "$requested_mode" = desktop ]; then exit 1; fi
                printf 'Opening the regular window, which works without it.\n\n'
                mode=window ;;
            *) exit 1 ;;
        esac
    fi

    # What was listed before isn't listed again. What only went to a log may not have been read, so
    # that is remembered separately.
    missing=$(missing_optional)
    seen_file=$root/data/setup-seen
    seen=" $(cat "$seen_file" 2>/dev/null || true) "
    if ! can_ask; then
        seen_file=$root/data/setup-logged
        seen="$seen$(cat "$seen_file" 2>/dev/null || true) "
    fi
    new=
    for part in $missing; do
        case $seen in *" $part "*) ;; *) new="$new $part" ;; esac
    done
    if [ -n "$new" ]; then
        printf 'The shell works without these, but does more with them:\n'
        # shellcheck disable=SC2086
        offer_parts $new || true
        printf 'This is only listed once. ./run --check shows it again.\n\n'
    fi
    # Without what is there now, so that it's listed if it goes missing later.
    missing=$(missing_optional)
    if [ "$missing" != "$(cat "$seen_file" 2>/dev/null || true)" ]; then
        printf '%s' "$missing" > "$seen_file" 2>/dev/null || true
    fi
}

print_status() {
    describe "$1"
    [ "$1" != quickshell ] || title="Quickshell $qs_version"
    if [ "$1" = quickshell ] || have "$1"; then status=ok; else status=missing; fi
    printf '\n  %-8s %s\n' "$status" "$title"
    # The missing ones are explained below, next to how to get them.
    [ "$status" = missing ] || para '           ' "$text"
}

# Shows everything the shell uses, whether it's there or not, and offers what is missing.
full_check() {
    require_quickshell
    detect_distro
    if ! probe_modules; then
        printf '%s\n' "Quickshell doesn't start, so its modules can't be checked. It says:" >&2
        printf '%s\n' "$result" | tail -n 15 >&2
        printf '%s\n' "If Qt was updated since Quickshell was installed or built, update or rebuild Quickshell too." >&2
        exit 1
    fi
    mode=desktop

    printf 'Needed:\n'
    for part in quickshell qml multimedia; do print_status "$part"; done
    have build || print_status build
    printf '\nOptional:\n'
    for part in $optional_parts; do
        if [ "$part" != nixlock ] && relevant "$part"; then print_status "$part"; fi
    done
    printf '\n'

    all="$(missing_required)$(missing_optional)"
    if [ -z "$all" ]; then
        printf 'Everything is there.\n'
        return
    fi
    printf 'Missing:\n'
    # shellcheck disable=SC2086
    if offer_parts $all; then probe_modules || true; fi
    [ -z "$(missing_required)" ]
}
