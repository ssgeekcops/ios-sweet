#!/bin/bash
# F15 fork: GitHub retired macos-14 (last image with Xcode 15). Xcode 16's iig emits
# `rpc.kernelContent`, a field xnu-8796's struct IORPC lacks -> add it (unused by this xnu).
set -euo pipefail
f=iokit/DriverKit/IORPC.h
[[ -f $f ]] || { echo "no $f" >&2; exit 1; }
grep -q kernelContent "$f" && exit 0
python3 - "$f" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
m = re.search(r'struct IORPC\s*\{(.*?)\n\};', s, re.S)
if not m:
    sys.exit("struct IORPC not found")
body = m.group(1)
s = s[:m.end(1)] + "\n\tbool               kernelContent;" + s[m.end(1):]
open(p, 'w').write(s)
print("IORPC: added kernelContent")
PY
grep -n -A8 'struct IORPC {' "$f" || grep -n -A8 'struct IORPC' "$f"
