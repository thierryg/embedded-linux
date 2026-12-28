#!/bin/sh
# caps.sh - the same program as root, as a user, and with one capability.
#
# Usage: caps.sh PROGRAM      as root; PROGRAM is the compiled rawsock.c
set -eu
work=$(mktemp -d /var/tmp/caps.XXXXXX); chmod 755 "$work"
trap 'rm -rf "$work" /var/cache/rawsock.txt' EXIT
cp "$1" "$work/rawsock"; chmod 755 "$work/rawsock"
user="setpriv --reuid=65534 --regid=65534 --clear-groups"

echo "== root";                       "$work/rawsock"
echo "== user nobody";                $user "$work/rawsock"
# [snippet:caps]
setcap cap_net_raw=ep "$work/rawsock"            # a property of the file
getcap "$work/rawsock"
$user "$work/rawsock"
# setpriv keeps its own capabilities until the first exec: hence two of them
$user setpriv --no-new-privs "$work/rawsock"     # the file no longer gives anything
setcap -r "$work/rawsock"
# the ambient set: a property of the process, given to an ordinary program
$user --inh-caps=+net_raw --ambient-caps=+net_raw "$work/rawsock"
# [/snippet]
