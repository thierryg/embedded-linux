#!/bin/bash
# test.sh - lab 19: read and change the U-Boot environment from Linux.
. "$(dirname "$0")/../env.sh"
need expect
log=$OUT/uboot-env/test.log
expect "$LABS/19-uboot-env/env.exp" "$LABS/19-uboot-env/run.sh" |
    sed 's/\r//g; s/\x1b\[[0-9;?]*[a-zA-Z]//g' >"$log" || { tail -n 40 "$log"; die "see $log"; }
# check WHAT PATTERN [COUNT]: the pattern must appear at least COUNT times (1).
check() {
    local found; found=$(grep -Ec "$2" "$log" || true)
    [ "$found" -ge "${3:-1}" ] || die "$1: \"$2\" found $found time(s) in $log"
    echo "ok  : $1"
}
check "environment read from flash"       "Loading Environment from Flash... OK"
check "partitions seen by Linux"          '^mtd1: .*"env"'
check "read by root and by a plain user"  "^system=linux"
check "write refused to a plain user"     "^REFUSED-USER"
check "write refused on a ro partition"   "^REFUSED-RO"
check "one start of the rescue system"    "on / type squashfs"  2
check "kernel parameter added"            "^console=.*loglevel=4"
check "'once' forgotten by U-Boot"        "^once=$"
check "then the normal system again"      "on / type ext4"
check "two failed starts"                 "Kernel panic" 2
check "automatic return"                  "^system=rescue"
echo "lab 19: OK"
