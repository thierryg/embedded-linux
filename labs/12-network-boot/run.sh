#!/bin/bash
# run.sh - start the board from the network: nothing but U-Boot is local.
#
#   1. U-Boot sends a DHCP request, gets an address and loads Image by TFTP
#   2. Linux gets the address again and mounts its root file system by NFS
. "$(dirname "$0")/../env.sh"
need expect
cd "$OUT/u-boot"
exec expect "$LABS/12-network-boot/netboot.exp" "$OUT/netboot/tftp"
