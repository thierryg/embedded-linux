#!/bin/sh
# install-deps.sh - install everything needed to build the labs and the book.
#
# Supported: Debian, Ubuntu, Linux Mint, Fedora, Red Hat Enterprise Linux
# (and its rebuilds: Rocky, AlmaLinux, CentOS Stream) and Gentoo.
#
# Usage: install-deps.sh [--dry-run] [--labs] [--book]
#   --labs       only the compilers, emulators and tools used by the labs
#   --book       only the tools needed to build the PDF
#   (default: both)
set -eu

DRY=0 WANT_EX=0 WANT_BOOK=0
for arg in "$@"; do
    case $arg in
        --dry-run)  DRY=1 ;;
        --labs)     WANT_EX=1 ;;
        --book)     WANT_BOOK=1 ;;
        -h|--help)  sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
    esac
done
[ $WANT_EX$WANT_BOOK = 00 ] && WANT_EX=1 WANT_BOOK=1

# --- privileges -------------------------------------------------------------
SUDO=
if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then SUDO=sudo
    elif command -v doas >/dev/null 2>&1; then SUDO=doas
    elif [ $DRY -eq 0 ]; then echo "run as root, or install sudo" >&2; exit 1
    fi
fi
run() {
    echo "+ $*"
    [ $DRY -eq 1 ] || "$@"
}
as_root() { run $SUDO "$@"; }

# --- distribution detection -------------------------------------------------
OS_RELEASE=${OS_RELEASE:-/etc/os-release}
[ -r "$OS_RELEASE" ] || { echo "cannot read $OS_RELEASE" >&2; exit 1; }
# shellcheck disable=SC1090
. "$OS_RELEASE"
ID=${ID:-unknown} ID_LIKE=${ID_LIKE:-}
case " $ID $ID_LIKE " in
    *" debian "*|*" ubuntu "*|*" linuxmint "*) FAMILY=apt ;;
    *" gentoo "*)                              FAMILY=portage ;;
    *" fedora "*|*" rhel "*|*" centos "*)      FAMILY=dnf ;;
    *) echo "unsupported distribution: $ID" >&2; exit 1 ;;
esac
echo "Detected: ${PRETTY_NAME:-$ID} (package family: $FAMILY)"

# --- Debian, Ubuntu, Mint ---------------------------------------------------
install_apt() {
    ex="build-essential gcc-aarch64-linux-gnu libc6-dev-arm64-cross bc bison flex
        libssl-dev libelf-dev libgnutls28-dev libncurses-dev kmod rsync cpio file
        python3 python3-setuptools python3-dev python3-pyelftools swig uuid-dev
        qemu-system-arm qemu-system-x86 qemu-user qemu-utils ipxe-qemu
        device-tree-compiler u-boot-tools curl ca-certificates git wget unzip
        xz-utils bzip2 perl gdb-multiarch squashfs-tools erofs-utils mtd-utils
        e2fsprogs dosfstools mtools genimage nfs-ganesha nfs-ganesha-vfs
        musl-tools debootstrap ovmf gdisk fdisk bsdextrautils debian-archive-keyring expect procps
        openssl cryptsetup-bin softhsm2 opensc rauc jq systemd libseccomp-dev libcap2-bin
        meson ninja-build cmake pkgconf strace ltrace gdb valgrind"
    book="pandoc graphviz texlive-latex-base texlive-latex-recommended
        texlive-latex-extra texlive-luatex texlive-fonts-recommended
        texlive-fonts-extra lmodern tex-gyre fonts-texgyre fonts-dejavu poppler-utils make"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    as_root apt-get update
    found="" missing=""
    for p in $pkgs; do
        if [ $DRY -eq 1 ] || [ -n "$(apt-cache madison "$p" 2>/dev/null)" ]
        then found="$found $p"; else missing="$missing $p"; fi
    done
    # shellcheck disable=SC2086
    as_root env DEBIAN_FRONTEND=noninteractive \
        apt-get install -y --no-install-recommends $found
    [ -z "$missing" ] || echo "Not available on this release (skipped):$missing"
}

# --- Fedora, RHEL and rebuilds ----------------------------------------------
install_dnf() {
    ex="gcc gcc-c++ make gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu
        bc bison flex openssl openssl-devel elfutils-libelf-devel gnutls-devel
        ncurses-devel kmod rsync cpio file diffutils findutils patch
        python3 python3-setuptools python3-devel python3-pyelftools swig libuuid-devel
        qemu-system-aarch64 qemu-system-x86 qemu-user qemu-img ipxe-roms-qemu
        dtc uboot-tools curl git wget unzip xz bzip2 perl gdb
        squashfs-tools erofs-utils mtd-utils mtd-utils-ubi e2fsprogs dosfstools
        mtools genimage nfs-ganesha nfs-ganesha-vfs musl-gcc debootstrap
        edk2-ovmf gdisk util-linux
        expect procps-ng veritysetup softhsm opensc rauc jq systemd libseccomp-devel libcap
        meson ninja-build cmake pkgconf-pkg-config strace ltrace valgrind"
    book="pandoc graphviz texlive-scheme-basic texlive-luatex texlive-luaotfload
        texlive-collection-latexrecommended texlive-collection-fontsrecommended
        texlive-tex-gyre texlive-tcolorbox texlive-framed texlive-float texlive-selnolig texlive-fvextra texlive-titlesec
        texlive-enumitem texlive-needspace texlive-natbib
        texlive-makeindex texlive-bibtex texlive-newunicodechar texlive-xurl
        texlive-lm dejavu-sans-fonts dejavu-sans-mono-fonts poppler-utils make"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    # RHEL keeps many -devel packages in CodeReady Builder and pandoc in EPEL.
    if [ "$ID" != fedora ]; then
        major=${VERSION_ID%%.*}
        as_root dnf install -y dnf-plugins-core
        if [ "$ID" = rhel ] && command -v subscription-manager >/dev/null 2>&1; then
            as_root subscription-manager repos --enable \
                "codeready-builder-for-rhel-$major-$(uname -m)-rpms" || true
        else
            as_root dnf config-manager --set-enabled crb ||
                as_root dnf config-manager --set-enabled powertools || true
        fi
        as_root dnf install -y \
            "https://dl.fedoraproject.org/pub/epel/epel-release-latest-$major.noarch.rpm" || true
    fi
    # dnf5 and dnf4 spell "ignore what does not exist" differently.
    if dnf --version 2>/dev/null | grep -q '^dnf5'; then skip=--skip-unavailable
    else skip=--setopt=strict=0; fi
    # shellcheck disable=SC2086
    as_root dnf install -y "$skip" $pkgs
}

# --- Gentoo -----------------------------------------------------------------
install_portage() {
    ex="sys-devel/crossdev sys-devel/bc sys-devel/bison sys-devel/flex
        dev-libs/openssl dev-libs/elfutils net-libs/gnutls sys-libs/ncurses
        sys-apps/kmod net-misc/rsync app-alternatives/cpio sys-apps/file
        dev-lang/python dev-python/setuptools dev-python/pyelftools dev-lang/swig
        app-emulation/qemu sys-apps/dtc dev-embedded/u-boot-tools net-misc/curl
        dev-vcs/git net-misc/wget app-arch/unzip app-arch/xz-utils dev-debug/gdb
        sys-fs/squashfs-tools sys-fs/erofs-utils sys-fs/mtd-utils sys-fs/e2fsprogs
        sys-fs/dosfstools sys-fs/mtools sys-libs/musl dev-util/debootstrap
        sys-firmware/edk2-bin sys-apps/gptfdisk
        dev-tcltk/expect sys-process/procps sys-fs/cryptsetup dev-libs/softhsm dev-libs/opensc
        app-misc/jq sys-libs/libseccomp sys-libs/libcap dev-build/meson dev-build/cmake
        dev-util/pkgconf dev-debug/strace dev-debug/ltrace dev-debug/valgrind"
    book="app-text/pandoc-bin media-gfx/graphviz dev-texlive/texlive-luatex
        dev-texlive/texlive-latexrecommended dev-texlive/texlive-latexextra
        dev-texlive/texlive-fontsrecommended dev-texlive/texlive-fontsextra
        media-fonts/dejavu app-text/poppler"
    pkgs=
    [ $WANT_EX   -eq 1 ] && pkgs="$pkgs $ex"
    [ $WANT_BOOK -eq 1 ] && pkgs="$pkgs $book"
    # shellcheck disable=SC2086
    as_root emerge --noreplace --keep-going --autounmask=y \
        --autounmask-continue=y $pkgs
}

install_$FAMILY
if [ $WANT_EX -eq 1 ]; then case $FAMILY in
    dnf) echo "Note: Fedora's cross compiler has no C library for user programs. Use the"
         echo "container (labs/Dockerfile), or CROSS_COMPILE= with the toolchain of lab 11." ;;
    portage) echo "Note: build the cross toolchain with: crossdev --target aarch64-linux-gnu"
         echo "and enable QEMU_SOFTMMU_TARGETS and QEMU_USER_TARGETS for aarch64." ;;
esac; fi
echo "Done."
