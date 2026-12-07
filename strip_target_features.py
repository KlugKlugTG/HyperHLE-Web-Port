# Strip the wasm target_features custom section: Rust 1.100 emits
# bulk-memory-opt / call-indirect-overlong entries that binaryen 119 doesn't know.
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
