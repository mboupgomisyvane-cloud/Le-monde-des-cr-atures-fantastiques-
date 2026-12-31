"""Reassemble and verify the original CH8 binary pack; no geometry alteration."""
import hashlib,json,zipfile,io
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
manifest=json.loads((ROOT/'tools/ch8-manifest.json').read_text())
parts=sorted((ROOT/'tools').glob('ch8-v1.part-*'))
assert len(parts)==25
packed=b''.join(p.read_bytes() for p in parts)
assert hashlib.sha256(packed).hexdigest()=="b41be72d7a5ff66c58620ee2f085da824366098a6f57c74c9b37c2e219a0259e"
output=ROOT/'assets/ch8';output.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(io.BytesIO(packed)) as z:
    assert len(z.namelist())==len(manifest) and set(z.namelist())==set(manifest)
    for name,record in manifest.items():
        assert Path(name).name==name
        data=z.read(name)
        assert len(data)==record['size'] and hashlib.sha256(data).hexdigest()==record['sha256'],name
        (output/name).write_bytes(data)
assert len(list(output.glob('*.glb')))==25
print('CH8 25 ORIGINAL GLB / MANIFEST VERIFIED')
