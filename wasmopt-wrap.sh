#!/bin/bash
# wasm-opt wrapper: Rust 1.100 emits target_features entries (bulk-memory-opt,
# call-indirect-overlong) that binaryen 119 doesn't recognize. Strip the whole
# target_features section before wasm-opt runs; emcc re-passes --mvp-features +
# explicit --enable-* flags itself, so dropping the section is safe.
if [ "$(basename "$1")" != "wasm-opt" ]; then
  exec "$@"
fi
in=""
prev=""
for arg in "$@"; do
  if [[ "$prev" == "-o" ]]; then out="$arg"; fi
  if [[ "$arg" != -* && "$prev" != "-o" && -z "$in" ]]; then
    in="$arg"
  fi
  prev="$arg"
done
stripped="$(mktemp /tmp/wasm-stripfeat-XXXXXX.wasm)"
python3 /home/.z/workspaces/con_lh8gGVYXJgWM6tAs/fork-web/strip_target_features.py "$in" "$stripped"
shift_args=("$@")
if [[ -n "$in" ]]; then
  for i in "${!shift_args[@]}"; do
    if [[ "${shift_args[$i]}" == "$in" ]]; then
      shift_args[$i]="$stripped"
      break
    fi
  done
fi
chmod 755 "$stripped" 2>/dev/null; exec "${shift_args[@]}"
