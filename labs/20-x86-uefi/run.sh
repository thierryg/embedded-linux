#!/bin/bash
# run.sh - start a PC in one of four ways.
#   run.sh mbr       BIOS (SeaBIOS) -> our MBR -> our VBR
#   run.sh uefi      UEFI (OVMF) -> Linux
#   run.sh payload   UEFI (OVMF) -> U-Boot -> Linux
#   run.sh firmware  U-Boot in place of the firmware -> Linux as an EFI program
. "$(dirname "$0")/../env.sh"
need qemu-system-x86_64
cd "$OUT/x86"
# directory of the UEFI firmware (Debian, Ubuntu; elsewhere: set OVMF_DIR)
ovmf=${OVMF_DIR:-/usr/share/OVMF}
# disk IMAGE BUS: QEMU options for a disk; on the q35 machine, "ide" is SATA.
disk() { echo "-drive file=$1,format=raw,if=$2,snapshot=on"; }
opts="-m 512M -display none -serial stdio -monitor none -no-reboot -net none"
case ${1:-} in
mbr)      # -nographic makes SeaBIOS copy its screen to the serial port
          exec qemu-system-x86_64 -m 64M -nographic -net none -drive file=mbr.img,format=raw,snapshot=on ;;
uefi|payload)
          img=direct.img; [ "$1" = uefi ] || img=payload.img
          cp "$ovmf/OVMF_VARS_4M.fd" vars.fd
          exec qemu-system-x86_64 $opts -M q35 \
              -drive if=pflash,format=raw,readonly=on,file="$ovmf/OVMF_CODE_4M.fd" \
              -drive if=pflash,format=raw,file=vars.fd $(disk $img ide) ;;
firmware) exec qemu-system-x86_64 $opts -M pc -bios u-boot.rom $(disk direct.img virtio) ;;
*)        die "usage: run.sh mbr|uefi|payload|firmware" ;;
esac
