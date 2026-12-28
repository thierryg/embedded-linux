#!/bin/sh
# hsm.sh - keep a private key in a PKCS#11 token (SoftHSM) and sign with it.
#
# Usage: hsm.sh DIRECTORY
# The commands are those of a hardware module: only the path of the module changes.
set -eu
mkdir -p "$1/tokens"; cd "$1"
export SOFTHSM2_CONF="$PWD/softhsm2.conf"
echo "directories.tokendir = $PWD/tokens" > "$SOFTHSM2_CONF"
MODULE=${MODULE:-$(ls /usr/lib/*/softhsm/libsofthsm2.so /usr/lib*/softhsm/libsofthsm2.so \
                     /usr/lib*/pkcs11/libsofthsm2.so 2>/dev/null | head -1)}
p11() { pkcs11-tool --module "$MODULE" "$@"; }

# [snippet:token]
p11 --init-token --slot-index 0 --label lab --so-pin 87654321
p11 --token-label lab --login --login-type so --so-pin 87654321 --init-pin --pin 1234
# The key is generated inside, may only sign, and only with these mechanisms
p11 --token-label lab --login --pin 1234 --keypairgen --key-type rsa:3072 \
    --label release --id 01 --usage-sign \
    --allowed-mechanisms SHA256-RSA-PKCS,SHA256-RSA-PKCS-PSS
# [/snippet]

# [snippet:use]
echo "firmware 1.0" > firmware
p11 --token-label lab --login --pin 1234 --sign --id 01 -m SHA256-RSA-PKCS \
    -i firmware -o firmware.sig
p11 --token-label lab --read-object --type pubkey --id 01 -o release.der
openssl dgst -sha256 -verify release.der -keyform DER -signature firmware.sig firmware
# [/snippet]

if p11 --token-label lab --login --pin 1234 --sign --id 01 -m MD5-RSA-PKCS \
       -i firmware -o bad.sig 2>md5.log
then echo "MD5 signature: accepted"; else echo "MD5 signature: $(grep -o 'CKR_[A-Z_]*' md5.log | head -1)"; fi
p11 --token-label lab --login --pin 1234 --list-objects --type privkey > objects.txt
grep -E 'Usage|Access|mechanisms' objects.txt
grep -q 'never extractable' objects.txt
