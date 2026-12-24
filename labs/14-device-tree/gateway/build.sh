#!/bin/bash
# build.sh - compile, merge, and check the device trees of the ACME gateway.
#
# Needs neither a board nor QEMU. It takes the headers and the bindings from the
# archive of the kernel. The last step needs dt-validate (pip install dtschema);
# without it, only the compiler checks the files.
# Results in $LAB_WORK/out/gateway: gateway.dtb, clock-card.dtbo, gateway-clock.dtb
. "$(dirname "$0")/../../env.sh"
need dtc fdtoverlay fdtget cpp
here=$LABS/14-device-tree/gateway
out=$OUT/gateway; mkdir -p "$out"
ref=$SRC/linux-$LINUX_VERSION-dt        # only a small part of the sources
bindings=$ref/Documentation/devicetree/bindings

if [ ! -d "$ref" ]; then
    fetch "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$LINUX_VERSION.tar.xz"
    rm -rf "$ref.tmp"; mkdir "$ref.tmp"
    tar -xf "$DL/linux-$LINUX_VERSION.tar.xz" --strip-components=1 -C "$ref.tmp" --wildcards \
        '*/include/dt-bindings/*' '*/include/uapi/linux/input-event-codes.h' \
        '*/Documentation/devicetree/bindings/*'
    mv "$ref.tmp" "$ref"
fi

# compile SOURCE RESULT: what "make dtbs" does. The C preprocessor handles
# #include and #define, then dtc writes the blob; -@ keeps the labels.
compile() {
    cpp -nostdinc -undef -D__DTS__ -x assembler-with-cpp -I "$ref/include" -I "$here" "$here/$1" |
        dtc -@ -I dts -O dtb -Wno-interrupt_provider -o "$out/$2" -
}

echo "--- compile the board and the card"
compile acme-gateway.dts gateway.dtb
compile acme-clock-card.dtso clock-card.dtbo

echo "--- merge them"
fdtoverlay -i "$out/gateway.dtb" -o "$out/gateway-clock.dtb" "$out/clock-card.dtbo"
i2c=/soc@10000000/i2c@120000
fdtget -l "$out/gateway-clock.dtb" $i2c
[ "$(fdtget "$out/gateway-clock.dtb" $i2c status)" = okay ]
[ "$(fdtget "$out/gateway-clock.dtb" $i2c/rtc@51 compatible)" = nxp,pcf8563 ]

if command -v dt-validate >/dev/null; then
    echo "--- check them against the official bindings"
    # Only the families of bindings used here: all of them would take minutes.
    # -m also reports the nodes that no binding describes.
    schema=$out/schema.json
    families="arm clock cpu eeprom gpio hwmon i2c interrupt-controller leds nvmem opp
              power regulator reserved-memory rtc serial timer watchdog"
    # shellcheck disable=SC2086
    [ -f "$schema" ] || (cd "$bindings" && dt-mk-schema -j $families) >"$schema" 2>"$out/schema.log"
    dt-validate -m -s "$schema" "$out/gateway-clock.dtb" 2>&1 | tee "$out/check.log"
    # "acme" is an invented vendor: the only message that we accept.
    if grep "\.dtb" "$out/check.log" | grep -qv "'acme,gateway', 'acme,a100'"; then
        die "the tree does not respect the bindings"
    fi
    dt-doc-validate -u "$here/bindings" "$here/bindings/misc/lab,blinker.yaml"
else
    echo "dt-validate not found: bindings not checked"
fi
echo "gateway: OK"
