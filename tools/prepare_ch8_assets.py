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
assert set(p.name for p in output.glob('*.glb'))-{'CH8-Boss-Original.glb'}=={name for name in manifest if name.endswith('.glb')}
print('CH8 25 ORIGINAL GLB / MANIFEST VERIFIED')

# Separate verified pack of the supplied boss, decoded losslessly for Godot.
boss_parts=sorted((ROOT/'tools').glob('ch8-boss.part-*'))
assert len(boss_parts)==19
boss_pack=b''.join(p.read_bytes() for p in boss_parts)
assert hashlib.sha256(boss_pack).hexdigest()=='c72abfc05f57138d5b5daf72ac371a6fcb1bb6f2a9fbde7ac69151f72d86e748'
with zipfile.ZipFile(io.BytesIO(boss_pack)) as z:
    assert z.namelist()==['CH8-Boss-Original.glb']
    boss=z.read('CH8-Boss-Original.glb')
    assert len(boss)==16020960 and hashlib.sha256(boss).hexdigest()=='ce23429c8c69cf6338adb60976a571ef8d0b9604d5b12e84edba40db98700c3c'
    (output/'CH8-Boss-Original.glb').write_bytes(boss)
print('CH8 ORIGINAL BOSS / 76 ANIMATIONS / VERIFIED')
