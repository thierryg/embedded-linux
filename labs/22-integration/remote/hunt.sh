#!/bin/sh
# hunt.sh - find the three errors of remote.c with strace, ltrace, gdb and valgrind.
#
# Usage: hunt.sh DIRECTORY      working directory, created if needed
# Each step shows the evidence given by one tool, then corrects one error with sed.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/class/input0" "$1/class/input1"; cd "$1"
echo "Power Button" > class/input0/name
echo "Lab Remote"   > class/input1/name
cp "$HERE/remote.c" .
build() { ${CC:-gcc} -g -O0 -Wall -Wextra -o remote remote.c; }

build
echo "== 1. strace: which files does it open?"
./remote class </dev/null || true
strace -e trace=openat -o trace.txt ./remote class </dev/null 2>/dev/null || true
grep name trace.txt
sed -i 's|"%s/name", list\[i\]->d_name|"%s/%s/name", directory, list[i]->d_name|' remote.c; build

echo "== 2. the files open now, but the message is the same: which strings are compared?"
./remote class </dev/null || true
if command -v ltrace >/dev/null; then
    ltrace -e strcmp ./remote class </dev/null 2>&1 | grep strcmp || true
fi
gdb -q -batch -ex 'break strcmp' -ex run -ex 'up' -ex 'print name' \
    --args ./remote class </dev/null 2>/dev/null | grep '^\$' || true
sed -i 's/"Lab remote"/"Lab Remote"/' remote.c; build

echo "== 3. it works, until it stops: where?"
echo nnpq > keys
./remote class <keys >out.txt 2>&1 || echo "exit status $?"
cat out.txt
gdb -q -batch -ex 'run class < keys' -ex backtrace ./remote 2>/dev/null |
    grep -E 'signal|remote.c:' || true
valgrind -q ./remote class <keys 2>&1 | grep -E 'Invalid|free|remote.c' | head -8
sed -i '/key == .q./{n;d}' remote.c; build
./remote class <keys
valgrind -q --leak-check=full --error-exitcode=9 ./remote class <keys >/dev/null
echo "no error left"
diff -u "$HERE/remote.c" remote.c > fixed.patch || true
