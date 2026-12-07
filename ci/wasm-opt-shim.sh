#!/bin/bash
# wasm-opt shim for CI: Rust 1.100 emits target_features entries (bulk-memory-opt,
# call-indirect-overlong) that binaryen 119 (emsdk 3.1.68) doesn't recognize.
# Strip the target_features custom section before the real wasm-opt runs;
# emcc re-passes --mvp-features + explicit --enable-* flags itself, so dropping
# the section is safe. The real binary must sit next to this shim as wasm-opt-real.
set -u
dir="$(cd "$(dirname "$0")" && pwd)"
real="$dir/wasm-opt-real"
if [ ! -x "$real" ]; then real="$dir/wasm-opt.orig"; fi

in=""
prev=""
for arg in "$@"; do
  if [[ "$prev" == "-o" ]]; then prev="$arg"; continue; fi
  if [[ -z "$in" && "$arg" != -* ]]; then in="$arg"; fi
  prev="$arg"
done

if [[ -z "$in" || ! -f "$in" || "${in##*.}" != "wasm" ]]; then
  exec "$real" "$@"
fi

# Drop rustc-pseudo feature flags that binaryen 119 (emsdk 3.1.68) doesn't know.
filtered=()
for arg in "$@"; do
  case "$arg" in
    --enable-bulk-memory-opt|--enable-call-indirect-overlong) continue ;;
  esac
  filtered+=("$arg")
done
# rustc's target spec enables atomics/simd/tail-call implicitly (they never
# appear in the metadata-derived CLI list), but binaryen 119 needs them explicit
# for validation. Adding enables only relaxes validation, never changes codegen.
for extra in --enable-threads --enable-simd --enable-tail-call; do
  if [[ " ${filtered[*]} " != *" $extra "* ]]; then filtered+=("$extra"); fi
done

stripped="$(mktemp /tmp/wasm-stripfeat-XXXXXX.wasm)"
python3 - "$in" "$stripped" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
data = open(src, 'rb').read()
p = 8
out = bytearray(data[:8])
while p < len(data):
    start = p
    sid = data[p]; p += 1
    s = 0; size = 0
    while True:
        b = data[p]; p += 1
        s |= (b & 0x7f) << size
        size += 7
        if b & 0x80 == 0:
            break
    sec_end = p + s
    if sid == 0 and b'target_features' in data[p:p+20]:
        p = sec_end
        continue
    out += data[start:sec_end]
    p = sec_end
open(dst, 'wb').write(out)
PY

exec "$real" "${filtered[@]/$in/$stripped}"
