#!/bin/bash
# emcc wrapper that removes `-fwasm-exceptions`.
#
# rustc >= 1.93 passes `-fwasm-exceptions` for wasm32-unknown-emscripten. That
# turns on emscripten's WASM_EXCEPTIONS, which makes the system libraries
# (libc++abi-except, libunwind-except) and every C++ object carry the exception
# handling proposal.
#
# The web port cannot use native wasm EH: src/coroutine.rs and src/web.rs
# suspend and resume the guest stack with Asyncify, and binaryen's Asyncify
# pass aborts on exception payloads:
#
#   unexpected expression type
#   UNREACHABLE executed at passes/Asyncify.cpp:1142
#   emcc: error: ... --asyncify ... failed (received SIGABRT (-6))
#
# So we drop the flag before emcc sees it; the build then uses the classic
# emscripten EH model, which Asyncify supports.
#
# Point CARGO_TARGET_WASM32_UNKNOWN_EMSCRIPTEN_LINKER at this script, or set
# EMCC_REAL to the real emcc binary.
set -u

self="$0"
real="${EMCC_REAL:-${self}.real}"
if [[ ! -x "$real" ]]; then
  for candidate in emcc "$(dirname "$(readlink -f "$self")")/emcc"; do
    if [[ "$candidate" != "$self" && -x "$(command -v "$candidate" 2>/dev/null)" ]]; then
      real="$candidate"
      break
    fi
  done
fi
if [[ ! -x "$real" ]] || [[ "$(readlink -f "$real")" == "$(readlink -f "$self")" ]]; then
  echo "emcc-wrap: cannot find the real emcc; set EMCC_REAL" >&2
  exit 1
fi

args=()
for arg in "$@"; do
  case "$arg" in
    -fwasm-exceptions) continue ;;
  esac
  args+=("$arg")
done

exec "$real" "${args[@]}"
