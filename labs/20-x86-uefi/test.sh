#!/bin/bash
# test.sh - lab 20: the four ways to start, and the two partition tables.
. "$(dirname "$0")/../env.sh"
here=$LABS/20-x86-uefi
# boot WAY SECONDS PATTERN...: starts the PC and looks for the patterns.
boot() {
    local way=$1 seconds=$2 log=$OUT/x86/$1.log p; shift 2
    timeout "$seconds" "$here/run.sh" "$way" </dev/null 2>&1 |
        sed 's/\r//g; s/\x1b\[[0-9;?=]*[a-zA-Z]//g' >"$log" || true
    for p; do grep -aEq "$p" "$log" || { tail -n 30 "$log"; die "$way: \"$p\" not found, see $log"; }; done
    echo "ok  : $way"
}
boot mbr 8 "MBR: running at 0x0600" "VBR: started from the active partition"
boot uefi 60 "BOOT: UEFI" "LAB20 DONE"
boot payload 60 "U-Boot 20.*-payload" "LAB20 DONE"
boot firmware 60 "U-Boot 20.*-fw" "BOOT: UEFI" "LAB20 DONE"
echo "lab 20: OK"
