"""Add the compiled standalone Android bridge before APK alignment/signing."""
import sys, zipfile, re
from pathlib import Path
apk, dex = map(Path, sys.argv[1:])
assert dex.read_bytes()[:4] == b'dex\n'
with zipfile.ZipFile(apk, 'a', compression=zipfile.ZIP_DEFLATED) as z:
    dex_indices = [1 if n == 'classes.dex' else int(n[7:-4]) for n in z.namelist() if re.fullmatch(r'classes(?:[2-9][0-9]*)?\.dex', n)]
    assert dex_indices
    name = f'classes{max(dex_indices) + 1}.dex'
    z.write(dex, name)
    assert z.testzip() is None
    print('Native update bridge packaged as', name)
