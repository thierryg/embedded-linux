#!/bin/sh
# pki.sh - create a small public key infrastructure, then use it for a TLS session.
#
# Usage: pki.sh DIRECTORY
# Creates ca, device (server), host (client) and release (code signing) keys and
# certificates in DIRECTORY, checks them, and runs a TLS 1.3 session in which both
# sides prove their identity.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; cd "$1"
rm -rf newcerts; mkdir -p newcerts; : > index.txt; echo 1000 > serial
O="/O=Embedded Linux labs"

# [snippet:ca]
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out ca.key
openssl req -new -x509 -days 3650 -config "$HERE/pki.cnf" -extensions v3_ca \
        -key ca.key -subj "$O/CN=Lab root" -out ca.crt
# [/snippet]

# [snippet:leaf]
# issue NAME PROFILE: key and request on the owner's side, certificate from the CA
issue() {
    openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$1.key"
    openssl req -new -config "$HERE/pki.cnf" -key "$1.key" -subj "$O/CN=$1" -out "$1.csr"
    openssl ca -batch -notext -config "$HERE/pki.cnf" -extensions "$2" \
            -in "$1.csr" -out "$1.crt" 2>/dev/null
}
issue device server
issue host client
issue release codesign
# [/snippet]

openssl verify -CAfile ca.crt -purpose sslserver device.crt
openssl verify -CAfile ca.crt -purpose sslclient host.crt
if openssl verify -CAfile ca.crt -purpose sslserver host.crt 2>/dev/null; then
    echo "error: a client certificate was accepted as a server" >&2; exit 1
fi
echo "client certificate refused for a server: OK"

# [snippet:tls]
sleep 4 | openssl s_server -accept 14433 -cert device.crt -key device.key \
        -CAfile ca.crt -Verify 1 -verify_return_error -quiet -tls1_3 >server.log 2>&1 &
server=$!
trap 'kill $server 2>/dev/null || true' EXIT
sleep 1
(echo "hello from the host"; sleep 1) |
    openssl s_client -connect 127.0.0.1:14433 -servername device.lab -verify_hostname device.lab \
            -CAfile ca.crt -cert host.crt -key host.key -verify_return_error \
            -no_ign_eof >client.log 2>&1 || true
# [/snippet]
sleep 1
grep -E '^New,|Verification|Negotiated TLS1.3 group|Peer signature type' client.log
grep 'hello from the host' server.log
