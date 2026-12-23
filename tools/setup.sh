#!/bin/bash
# Prepares everything needed to build AniFeed on Debian or Ubuntu: Apple's old linker, the iOS 9.3 SDK stubs
# and the signing tool. Everything goes into .toolchain/.
# First install:  sudo apt install clang llvm cmake ninja-build autoconf automake libtool make git python3 \
#                     pkg-config libssl-dev libplist-dev uuid-dev
set -euo pipefail
. "$(dirname "$0")/common.sh"
for c in clang clang++ cmake ninja autoreconf git python3 make; do command -v $c >/dev/null || { echo "Missing: $c (see the list at the top of tools/setup.sh)"; exit 1; }; done
export GIT_LFS_SKIP_SMUDGE=1
SDK=$TC/iPhoneOS9.3.sdk; mkdir -p "$TC/src" "$TC/bin"

step "Sources"
get libdispatch https://github.com/swiftlang/swift-corelibs-libdispatch 0c24308df108631e981a640ac47c4dd563689320
get libtapi     https://github.com/tpoechtrager/apple-libtapi          2a5705470a92691520fa2ff589482ea6c4039740
get cctools     https://github.com/tpoechtrager/cctools-port           7c795a0577400813459beed403ac1399197cd9a5
get ldid        https://github.com/ProcursusTeam/ldid                  18255c55405ab1702d8677bf42018eadc76e0b87
if [ ! -d "$TC/src/sdks/iPhoneOS9.3.sdk" ]; then
  mkdir -p "$TC/src/sdks"; cd "$TC/src/sdks"; git init -q; git sparse-checkout set --no-cone '/iPhoneOS9.3.sdk/'
  git remote add origin https://github.com/theos/sdks 2>/dev/null || true; git config remote.origin.promisor true; git config remote.origin.partialclonefilter blob:none
  git fetch -q --depth 1 --filter=blob:none origin 0222fd5413cf4b9af096f37b4621afa2688572f7; git checkout -q FETCH_HEAD
fi

if [ ! -x "$TC/bin/arm-apple-darwin11-ld" ]; then
  step "Linker (this takes a while)"
  cd "$TC/src/libdispatch"; cmake -G Ninja -S . -B b -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$TC" -DCMAKE_INSTALL_LIBDIR=lib -DBUILD_TESTING=OFF >/dev/null; ninja -C b install >/dev/null
  cd "$TC/src/libtapi"; CC=clang CXX=clang++ INSTALLPREFIX="$TC" JOBS=$JOBS ./build.sh >build.log 2>&1 || { tail -20 build.log; exit 1; }; ./install.sh >>build.log 2>&1
  cd "$TC/src/cctools/cctools"; export LD_LIBRARY_PATH="$TC/lib"
  ./configure --prefix="$TC" --target=arm-apple-darwin11 --with-libtapi="$TC" --with-libdispatch="$TC" --with-libblocksruntime="$TC" CC=clang CXX=clang++ LDFLAGS="-Wl,-rpath,$TC/lib" >configure.out 2>&1 || { tail -20 configure.out; exit 1; }
  make -j"$JOBS" >make.out 2>&1 || { grep -m5 "error" make.out; exit 1; }; make install >>make.out 2>&1
fi
[ -x "$TC/bin/ldid" ] || { step "Signing tool"; make -C "$TC/src/ldid" >/dev/null 2>&1; cp "$TC/src/ldid/ldid" "$TC/bin/"; }

if [ ! -d "$SDK" ]; then
  step "SDK stubs"
  cp -r "$TC/src/sdks/iPhoneOS9.3.sdk" "$SDK.new"; python3 "$ROOT/tools/fix_sdk.py" "$SDK.new"; mv "$SDK.new" "$SDK"
fi
step "Ready. Now run ./build.sh"
