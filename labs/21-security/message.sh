#!/bin/sh
# message.sh - sign, then encrypt a message, first the wrong way, then the right way.
#
# Usage: message.sh DIRECTORY      (working directory, created if needed)
set -eu
mkdir -p "$1"; cd "$1"
openssl genrsa -out sender.key 3072 2>/dev/null
openssl genrsa -out receiver.key 3072 2>/dev/null
openssl rsa -in sender.key -pubout -out sender.pub 2>/dev/null
openssl rsa -in receiver.key -pubout -out receiver.pub 2>/dev/null
head -c 1000000 /dev/urandom > message

# RSA alone cannot do it: the message is larger than the key.
if openssl pkeyutl -encrypt -pubin -inkey receiver.pub -in message -out big.enc 2>err.log
then echo "unexpected success" >&2; exit 1
else echo "RSA alone: $(grep -o 'data too large for key size' err.log | head -1)"; fi

# [snippet:hybrid]
# Sender: a signature, a random session key, the data with AES, the session key with RSA
openssl dgst -sha256 -sign sender.key -out message.sig message
openssl rand -hex 32 > session
openssl enc -aes-256-ctr -pbkdf2 -pass file:session -in message -out message.enc
openssl pkeyutl -encrypt -pubin -inkey receiver.pub -pkeyopt rsa_padding_mode:oaep \
        -pkeyopt rsa_oaep_md:sha256 -in session -out session.enc

# Receiver: the inverse, and the signature decides
openssl pkeyutl -decrypt -inkey receiver.key -pkeyopt rsa_padding_mode:oaep \
        -pkeyopt rsa_oaep_md:sha256 -in session.enc -out session.dec
openssl enc -d -aes-256-ctr -pbkdf2 -pass file:session.dec -in message.enc -out message.dec
openssl dgst -sha256 -verify sender.pub -signature message.sig message.dec
# [/snippet]

# Counter mode does not detect a change: one bit of the ciphertext, one bit of the text.
python3 -I - message.enc <<'P'
import sys
path = sys.argv[1]
data = bytearray(open(path, 'rb').read())
data[500] ^= 1
open(path, 'wb').write(data)
P
openssl enc -d -aes-256-ctr -pbkdf2 -pass file:session.dec -in message.enc -out message.bad
echo "bytes changed after decryption: $(cmp -l message message.bad | wc -l), no error from AES-CTR"
openssl dgst -sha256 -verify sender.pub -signature message.sig message.bad 2>/dev/null || true
