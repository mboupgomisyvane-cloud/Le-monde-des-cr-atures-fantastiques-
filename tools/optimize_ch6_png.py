"""Repack exact buffers, canonicalize duplicate accessor data, recompress PNG losslessly."""
import sys,json,struct,io,ctypes,zlib,copy,hashlib
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parent))
from optimize_ch6 import parse,payload,png_chunks,png_build
source=Path(sys.argv[1]);out=Path(sys.argv[2])
old,b=parse(source);j=copy.deepcopy(old)
lib=ctypes.CDLL('libdeflate.so.0')
lib.libdeflate_alloc_compressor.argtypes=[ctypes.c_int];lib.libdeflate_alloc_compressor.restype=ctypes.c_void_p
lib.libdeflate_zlib_compress_bound.argtypes=[ctypes.c_void_p,ctypes.c_size_t];lib.libdeflate_zlib_compress_bound.restype=ctypes.c_size_t
lib.libdeflate_zlib_compress.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t];lib.libdeflate_zlib_compress.restype=ctypes.c_size_t
lib.libdeflate_free_compressor.argtypes=[ctypes.c_void_p]
def deflate(d,level):
 c=lib.libdeflate_alloc_compressor(level);n=lib.libdeflate_zlib_compress_bound(c,len(d));o=ctypes.create_string_buffer(n)
 size=lib.libdeflate_zlib_compress(c,d,len(d),o,n);lib.libdeflate_free_compressor(c)
 return o.raw[:size]
def pngopt(data):
 oldchunks=png_chunks(data);packed=b''.join(d for t,d in oldchunks if t==b'IDAT');plain=zlib.decompress(packed);best=packed
 for level in [8,10,12]:
  d=deflate(plain,level)
  if len(d)<len(best):best=d
  print('libdeflate',level,len(d),flush=True)
 if len(best)==len(packed):return data
 chunks=[];done=False
 for t,d in oldchunks:
  if t==b'IDAT':
   if not done:chunks.append((t,best));done=True
  else:chunks.append((t,d))
 nb=png_build(chunks)
 a=Image.open(io.BytesIO(data));n=Image.open(io.BytesIO(nb))
 assert a.size==n.size and a.convert('RGBA').tobytes()==n.convert('RGBA').tobytes() and a.info==n.info
 return nb
data=bytearray();dedup={};newviews=[];viewmap={};viewkeys={}
images={i['bufferView'] for i in j['images']}
def put(d):
 if d in dedup:return dedup[d]
 data.extend(b'\0'*((-len(data))%4));off=len(data);data.extend(d);dedup[d]=off;return off
for i,v in enumerate(j['bufferViews']):
 d=payload(old,b,i);e=v.get('extensions',{}).get('EXT_meshopt_compression')
 if i in images:d=pngopt(d)
 off=put(d)
 if e:e['byteOffset']=off;e['byteLength']=len(d)
 else:v['byteOffset']=off;v['byteLength']=len(d)
 key=copy.deepcopy(v)
 if e and v.get('buffer')!=0:key.pop('byteOffset',None)
 k=json.dumps(key,sort_keys=True,separators=(',',':'))
 if k not in viewkeys:viewkeys[k]=len(newviews);newviews.append(v)
 viewmap[i]=viewkeys[k]
j['bufferViews']=newviews
for i in j['images']:i['bufferView']=viewmap[i['bufferView']]
newacc=[];accmap={};acckeys={}
for i,a in enumerate(j['accessors']):
 if 'bufferView' in a:a['bufferView']=viewmap[a['bufferView']]
 if 'sparse' in a:
  for k in ['indices','values']:a['sparse'][k]['bufferView']=viewmap[a['sparse'][k]['bufferView']]
 k=json.dumps(a,sort_keys=True,separators=(',',':'))
 if k not in acckeys:acckeys[k]=len(newacc);newacc.append(a)
 accmap[i]=acckeys[k]
j['accessors']=newacc
for m in j['meshes']:
 for p in m['primitives']:
  p['attributes']={k:accmap[v] for k,v in p['attributes'].items()}
  if 'indices' in p:p['indices']=accmap[p['indices']]
  for t in p.get('targets',[]): 
   for k,v in t.items():t[k]=accmap[v]
for s in j.get('skins',[]):
 if 'inverseBindMatrices' in s:s['inverseBindMatrices']=accmap[s['inverseBindMatrices']]
for a in j['animations']:
 for s in a['samplers']:
  for k in ['input','output']:s[k]=accmap[s[k]]
data.extend(b'\0'*((-len(data))%4));j['buffers'][0]['byteLength']=len(data)
# Validate every original accessor and original sample stream through remapping.
for i,a in enumerate(old['accessors']):
 a2=copy.deepcopy(a)
 if 'bufferView' in a2:a2['bufferView']=viewmap[a2['bufferView']]
 if 'sparse' in a2:
  for k in ['indices','values']:a2['sparse'][k]['bufferView']=viewmap[a2['sparse'][k]['bufferView']]
 assert a2==j['accessors'][accmap[i]]
for i in range(len(old['bufferViews'])):
 if i not in images:assert payload(old,b,i)==payload(j,data,viewmap[i])
for a,a2 in zip(old['animations'],j['animations']):
 assert a['channels']==a2['channels'] and a['name']==a2['name']
 for s,s2 in zip(a['samplers'],a2['samplers']):
  assert {**s,'input':accmap[s['input']],'output':accmap[s['output']]}==s2
js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(data))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(data),b'BIN\0')+data)
print('RESULT',source.stat().st_size,out.stat().st_size,hashlib.sha256(out.read_bytes()).hexdigest(),len(newviews),len(newacc),flush=True)
