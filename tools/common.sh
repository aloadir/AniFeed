# Shared settings. ANIFEED_TOOLCHAIN can point to a toolchain kept somewhere else.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TC="${ANIFEED_TOOLCHAIN:-$ROOT/.toolchain}"
LLVM="${LLVM_BIN:-$(ls -d /usr/lib/llvm-*/bin 2>/dev/null | sort -V | tail -1)}"
JOBS="${JOBS:-$(nproc)}"
# get <folder> <address> <commit>: downloads exactly one commit
get(){
  [ "$(git -C "$TC/src/$1" rev-parse HEAD 2>/dev/null)" = "$3" ] && return 0
  mkdir -p "$TC/src/$1"; git -C "$TC/src/$1" init -q
  git -C "$TC/src/$1" fetch -q --depth 1 "$2" "$3"
  git -C "$TC/src/$1" checkout -q FETCH_HEAD
}
step(){ printf '\n== %s\n' "$1"; }
