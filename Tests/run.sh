#!/bin/bash
# Runs the app's own logic on Linux. Needs:  sudo apt install clang gobjc libgnustep-base-dev python3
set -euo pipefail
cd "$(dirname "$0")"; W=$PWD/../obj/tests; mkdir -p "$W"
python3 gen.py "$W"
INC=$(ls -d /usr/lib/gcc/*/*/include/objc | tail -1)
FLAGS=$(gnustep-config --objc-flags | tr ' ' '\n' | grep -vE '^-fblocks|^-M|^-g|^-O' | tr '\n' ' ')
cd "$W"
clang $FLAGS -isystem "$(dirname "$INC")" -fobjc-runtime=gcc -fno-blocks -fconstant-string-class=NSConstantString -U__BLOCKS__ -w \
  test.m AFCore.m AFMal.m AFHistory.m -o run $(gnustep-config --base-libs)
./run
