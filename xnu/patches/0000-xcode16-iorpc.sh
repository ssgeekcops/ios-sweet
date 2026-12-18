#!/bin/bash
# F15 fork: GitHub retired macos-14 (last image with Xcode 15). Xcode 16's iig generates
#   IORPC rpc = { ..., .kernelContent = &buf.msg.content.__hdr }   (send side)
#   IORPCMessage * msg = rpc.kernelContent;                         (kernel _Dispatch)
# xnu-8796's struct IORPC lacks that field -> add `IORPCMessage * kernelContent` to both header
# copies and fill it wherever this xnu builds an IORPC by hand (IOUserServer.cpp), with the same
# pointer the old code derives via IORPCMessageFromMach(message, false).
set -euo pipefail
for f in iokit/DriverKit/IORPC.h iokit/IOKit/IORPC.h; do
    [[ -f $f ]] || { echo "no $f" >&2; exit 1; }
    python3 - "$f" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
s = re.sub(r'\n\tbool +kernelContent;', '', s)          # earlier (wrong) version of this fix
if 'kernelContent' not in s:
    m = re.search(r'struct IORPC\s*\{(.*?)\n\};', s, re.S)
    if not m:
        sys.exit("struct IORPC not found in " + p)
    s = s[:m.end(1)] + "\n\tIORPCMessage     * kernelContent;" + s[m.end(1):]
open(p, 'w').write(s)
PY
    grep -n -A7 'struct IORPC {' "$f"
done
f=iokit/Kernel/IOUserServer.cpp
python3 - "$f" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
a_old = "IORPC rpc = { .message = msgin, .reply = msgout, .sendSize = msgin->msgh.msgh_size, .replySize = replyAlloc };"
a_new = "IORPC rpc = { .message = msgin, .reply = msgout, .sendSize = msgin->msgh.msgh_size, .replySize = replyAlloc, .kernelContent = IORPCMessageFromMach(msgin, false) };"
b_old = "\trpc.replySize = ((uint32_t) (sizeof(buffer.buffer) - inSize));    // inSize was checked\n"
b_new = b_old + "\trpc.kernelContent = IORPCMessageFromMach(mach, false);\n"
if a_new not in s:
    assert s.count(a_old) == 1, "IOUserServer: IORPC initialiser not found"
    s = s.replace(a_old, a_new)
if "rpc.kernelContent = IORPCMessageFromMach(mach, false);" not in s:
    assert s.count(b_old) == 1, "IOUserServer: rpc.replySize assignment not found"
    s = s.replace(b_old, b_new)
open(p, 'w').write(s)
print(p + ": kernelContent filled at both IORPC constructions")
PY
