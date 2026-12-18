#!/bin/bash
# F15 fork: GitHub retired macos-14 (last image with Xcode 15). Xcode 16's iig emits
# `rpc.kernelContent`, a field xnu-8796's struct IORPC lacks -> add it (unused by this xnu).
# xnu-8796 has two copies of the header (DriverKit/ and IOKit/) - patch both.
set -euo pipefail
for f in iokit/DriverKit/IORPC.h iokit/IOKit/IORPC.h; do
    [[ -f $f ]] || { echo "no $f" >&2; exit 1; }
    grep -q kernelContent "$f" && { echo "$f: already has kernelContent"; continue; }
    python3 - "$f" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
m = re.search(r'struct IORPC\s*\{(.*?)\n\};', s, re.S)
if not m:
    sys.exit("struct IORPC not found in " + p)
s = s[:m.end(1)] + "\n\tbool               kernelContent;" + s[m.end(1):]
open(p, 'w').write(s)
print(p + ": added kernelContent")
PY
    grep -n -A7 'struct IORPC {' "$f"
done
