#!/bin/bash
# server.sh - prepare the TFTP directory and start the NFS server (as root).
#
# Usage: server.sh start | stop
#
# On a real network use dnsmasq for DHCP and TFTP and the NFS server of the
# kernel (see dnsmasq.conf and exports). Here QEMU plays the DHCP and TFTP
# servers, and Ganesha, which runs in user space, serves NFS.
. "$(dirname "$0")/../env.sh"
here=$LABS/12-network-boot
net=$OUT/netboot
case ${1:-} in
start)
    [ "$(id -u)" = 0 ] || die "the NFS server needs root (use the container)"
    mkdir -p "$net/tftp" "$net/rootfs" /run/ganesha /var/lib/nfs/ganesha
    # A separate copy, because the board writes in it. Everything belongs to root.
    cp -a "$OUT/rootfs/root/." "$net/rootfs/"
    chown -R 0:0 "$net/rootfs"
    cp "$OUT/kernel/Image" "$net/tftp/"
    sed "s|@ROOT@|$net/rootfs|" "$here/ganesha.conf" >"$net/ganesha.conf"
    ganesha.nfsd -f "$net/ganesha.conf" -L "$net/ganesha.log" -p /run/ganesha.pid
    for _ in $(seq 50); do
        (exec 3<>/dev/tcp/127.0.0.1/2049) 2>/dev/null && exit 0
        sleep 0.2
    done
    tail "$net/ganesha.log"; die "the NFS server does not answer" ;;
stop)
    kill "$(cat /run/ganesha.pid)" ;;
*)  die "usage: $0 start|stop" ;;
esac
