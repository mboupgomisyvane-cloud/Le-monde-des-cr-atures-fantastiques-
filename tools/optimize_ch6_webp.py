"""Lossless texture container conversion; exact RGBA check and immutable original streams."""
import io,json,struct,hashlib,copy,sys
from pathlib import Path
from PIL import Image
from optimize_ch6 import parse,payload
def optimize(src,dst):
 j,raw=parse(src);original=copy.deepcopy(j)
 image_ids={im['bufferView']:i for i,im in enumerate(j['images'])}
 b=bytearray();dedup={};converted=set()
 def put(data):
  if data in dedup:return dedup[data]
  b.extend(b'\0'*((-len(b))%4));off=len(b);b.extend(data);dedup[data]=off;return off
 for i,v in enumerate(j['bufferViews']):
  data=payload(original,raw,i);e=v.get('extensions',{}).get('EXT_meshopt_compression')
  if i in image_ids:
   im=Image.open(io.BytesIO(data))
   # Avoid changing PNG-specific color profiles or gamma/chromaticity metadata.
   if not any(k in im.info for k in ('gamma','chromaticity')):
    out=io.BytesIO()
    kw={'icc_profile':im.info['icc_profile']} if 'icc_profile' in im.info else {}
    im.save(out,format='WEBP',lossless=True,quality=100,method=6,exact=True,**kw)
    nb=out.getvalue();decoded=Image.open(io.BytesIO(nb))
    assert decoded.size==im.size and decoded.convert('RGBA').tobytes()==im.convert('RGBA').tobytes()
    if len(nb)<len(data):
     imid=image_ids[i];j['images'][imid]['mimeType']='image/webp';converted.add(imid)
     print(src.name,'texture',len(data),'->',len(nb),flush=True);data=nb
  off=put(data)
  if e:e['byteOffset']=off;e['byteLength']=len(data)
  else:v['byteOffset']=off;v['byteLength']=len(data)
 if not converted:raise RuntimeError('No exact beneficial texture conversion')
 for tex in j['textures']:
  if tex.get('source') in converted:
   tex.setdefault('extensions',{})['EXT_texture_webp']={'source':tex.pop('source')}
 for field in ('extensionsUsed','extensionsRequired'):
  if 'EXT_texture_webp' not in j.setdefault(field,[]):j[field].append('EXT_texture_webp')
 b.extend(b'\0'*((-len(b))%4));j['buffers'][0]['byteLength']=len(b)
 js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
 dst.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(b))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(b),b'BIN\0')+b)
 new,newb=parse(dst)
 assert new['animations']==original['animations'] and new['accessors']==original['accessors'] and new['nodes']==original['nodes']
 for i in range(len(original['bufferViews'])):
  if i not in image_ids:assert payload(new,newb,i)==payload(original,raw,i)
 print(src.name,src.stat().st_size,dst.stat().st_size,hashlib.sha256(dst.read_bytes()).hexdigest(),flush=True)
if __name__=='__main__':
 optimize(Path(sys.argv[1]),Path(sys.argv[2]))
