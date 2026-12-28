# Dockerfile - the lab environment on Debian 13, for any host with Docker.
# Build: docker build -t embedded-lab labs
# Run:   docker run --rm -it -v "$PWD:/book" -v embedded-lab:/work embedded-lab
FROM debian:13
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf libc6-dev-arm64-cross \
    bc bison flex libssl-dev libelf-dev libgnutls28-dev libncurses-dev kmod rsync cpio file \
    python3 python3-setuptools python3-dev python3-pyelftools swig uuid-dev \
    qemu-system-arm qemu-system-x86 qemu-user qemu-utils ipxe-qemu ovmf device-tree-compiler u-boot-tools \
    curl ca-certificates git wget unzip xz-utils bzip2 perl gdb-multiarch \
    squashfs-tools erofs-utils mtd-utils e2fsprogs dosfstools mtools genimage gdisk fdisk \
    nfs-ganesha nfs-ganesha-vfs musl-dev musl-tools debian-archive-keyring debootstrap expect socat procps ccache \
    openssl cryptsetup-bin softhsm2 opensc pkcs11-provider rauc jq systemd libseccomp-dev libcap2-bin \
    meson ninja-build cmake pkgconf strace ltrace gdb valgrind
ENV LAB_WORK=/work
WORKDIR /book/labs
