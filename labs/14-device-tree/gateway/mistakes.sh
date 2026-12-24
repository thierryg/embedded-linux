#!/bin/bash
# mistakes.sh - put mistakes in the gateway and show which tool finds them.
#
# This is the origin of the table "Who finds which mistake" of the book. The
# files of the example are not modified. Run build.sh first, with dt-validate:
# it prepares the headers and the rules.
. "$(dirname "$0")/../../env.sh"
need dtc cpp fdtoverlay dt-validate
here=$LABS/14-device-tree/gateway
out=$OUT/gateway
ref=$SRC/linux-$LINUX_VERSION-dt
[ -s "$out/schema.json" ] || die "run build.sh first, with dt-validate installed"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

# try TITLE SED_EXPRESSION EXPECTED: changes the board, compiles it, checks it,
# and verifies that the expected message appears.
try() {
    echo "--- $1"
    sed "$2" "$here/acme-gateway.dts" >"$work/bad.dts"
    ! cmp -s "$work/bad.dts" "$here/acme-gateway.dts" || die "the mistake was not made"
    rm -f "$work/bad.dtb"
    {
        cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp -I "$ref/include" -I "$here" "$work/bad.dts" |
            dtc -@ -I dts -O dtb -Wno-interrupt_provider -o "$work/bad.dtb" - || true
        [ ! -f "$work/bad.dtb" ] || dt-validate -s "$out/schema.json" "$work/bad.dtb" || true
    } >"$work/log" 2>&1
    grep -F -m 1 -- "$3" "$work/log" || { cat "$work/log"; die "message not found: $3"; }
}

try "unknown label" 's/&uart0 {/\&uart9 {/' "uart9 not found"
try "the address of the name is not the one of reg" 's/reg = <0x48>/reg = <0x49>/' 'expected "49"'
try "a string instead of a number" 's/clock-frequency = <400000>/clock-frequency = "fast"/' "is not one of [100000, 400000"
try "a property forbidden for this chip" 's/ti,tmp75/national,lm75/' "False schema does not allow [[5, 8]]"

echo "--- an overlay on a base compiled without -@"
dtc -q -I dtb -O dts "$out/gateway.dtb" | sed '/__symbols__ {/,/};/d' |
    dtc -q -I dts -O dtb -o "$work/nosym.dtb" -
if fdtoverlay -i "$work/nosym.dtb" -o "$work/merged.dtb" "$out/clock-card.dtbo" 2>"$work/log"; then
    die "the overlay should have been refused"
fi
# Version 1.6 of dtc says FDT_ERR_NOTFOUND; 1.7 says FDT_ERR_BADOFFSET and explains.
grep -E "FDT_ERR_(NOTFOUND|BADOFFSET)|__symbols__" "$work/log"
echo "mistakes: OK"
