#!/bin/sh
# fit.sh - why the configuration of a FIT image must be signed, not only its parts.
#
# Usage: fit.sh DIRECTORY
# Builds images with a signature on each part, then with a signature on the
# configuration, and exchanges the device trees of two versions. fit_check_sign contains
# the verification code of U-Boot; it is compiled by lab 10 (or: make tools-only).
set -eu
CHECK=${FIT_CHECK_SIGN:-${LAB_WORK:-$HOME/embedded-lab}/out/u-boot/tools/fit_check_sign}
[ -x "$CHECK" ] || { echo "skipped: $CHECK not found, build lab 10 first"; exit 0; }
mkdir -p "$1"; cd "$1"; mkdir -p keys
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out keys/dev.key 2>/dev/null
openssl req -batch -new -x509 -key keys/dev.key -subj /CN=dev -out keys/dev.crt
head -c 100000 /dev/urandom > kernel.bin
for v in 1 2; do
    echo "/dts-v1/; / { model = \"version $v\"; };" | dtc -q -O dtb -o "v$v.dtb" -
done

# its FILE DTB SIGN-PARTS SIGN-CONF: writes the description of an image
its() {
    part=""; conf=""
    [ "$3" = 0 ] || part='signature-1 { algo = "sha256,rsa2048"; key-name-hint = "dev"; };'
    [ "$4" = 0 ] || conf='signature-1 { algo = "sha256,rsa2048"; key-name-hint = "dev"; sign-images = "kernel", "fdt"; };'
    cat > "$1" <<T
/dts-v1/;
/ { description = "lab"; #address-cells = <1>;
  images {
    kernel { data = /incbin/("kernel.bin"); type = "kernel"; arch = "arm64"; os = "linux";
      compression = "none"; load = <0>; entry = <0>; hash-1 { algo = "sha256"; }; $part };
    fdt { data = /incbin/("$2"); type = "flat_dt"; arch = "arm64"; compression = "none";
      hash-1 { algo = "sha256"; }; $part };
  };
  configurations { default = "conf"; conf { kernel = "kernel"; fdt = "fdt"; $conf }; };
};
T
}

# sign FILE.its FILE.itb KEY.dtb: signs, and writes the public key as "required"
sign() {
    echo '/dts-v1/; / { };' | dtc -q -O dtb -p 4096 -o "$3" -
    mkimage -f "$1" -k keys -K "$3" -r "$2" >/dev/null
}

# [snippet:mix]
# 1. Each part is signed. The attacker assembles the kernel of one release and the
#    device tree of another: every signature is genuine.
its v1.its v1.dtb 1 0; sign v1.its v1.itb parts.dtb
its v2.its v2.dtb 1 0; sign v2.its v2.itb parts.dtb
cp v2.itb mixed.itb
for p in data signature-1/value hash-1/value; do
    case $p in */*) n=/images/fdt/${p%/*} q=${p#*/} ;; *) n=/images/fdt q=$p ;; esac
    fdtput -t bx mixed.itb "$n" "$q" $(fdtget -t bx v1.itb "$n" "$q")
done
# [/snippet]
# check IMAGE KEY EXPECTED: prints the decision of the code of U-Boot
check() {
    if "$CHECK" -f "$1" -k "$2" >check.log 2>&1
    then r=accepted; else r=refused; fi
    echo "$1: $r"
    [ "$r" = "$3" ] || { cat check.log; exit 1; }
}
echo "signature on the parts"
check v2.itb parts.dtb accepted
check mixed.itb parts.dtb accepted            # the attack succeeds

# 2. The configuration is signed: the combination is protected.
its c1.its v1.dtb 0 1; sign c1.its c1.itb conf.dtb
its c2.its v2.dtb 0 1; sign c2.its c2.itb conf.dtb
cp c2.itb cmixed.itb
for p in data hash-1/value; do
    case $p in */*) n=/images/fdt/${p%/*} q=${p#*/} ;; *) n=/images/fdt q=$p ;; esac
    fdtput -t bx cmixed.itb "$n" "$q" $(fdtget -t bx c1.itb "$n" "$q")
done
echo "signature on the configuration"
check c2.itb conf.dtb accepted
check cmixed.itb conf.dtb refused
