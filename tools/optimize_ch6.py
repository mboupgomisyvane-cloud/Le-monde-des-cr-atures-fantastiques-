"""Lossless GLB repack: exact original meshopt streams / pixels and append bespoke skeletal clips."""
import pathlib,struct,json,copy,io,hashlib,zlib,math,sys
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation
from concurrent.futures import ThreadPoolExecutor
P=pathlib.Path
NAMES={
'Cerbère des nuages animé du CH6.glb':('CH6-Cerbere-des-Nuages-Anime.glb','cerbere'),
'Pégase céleste du CH6 animé.glb':('CH6-Pegase-Celeste-Anime.glb','pegase'),
'boss du CH6 animé.glb':('CH6-Boss-Divin-Anime.glb','boss'),
'celui qui dit la quête secondaire du CH6 anime.glb':('CH6-Theon-Demi-Dieu-Anime.glb','theon'),
'cerf de lumière de Zeus anime du chapitre 6.glb':('CH6-Cerf-Lumiere-Zeus-Anime.glb','cerf'),
'griffon sacré animé du CH6.glb':('CH6-Griffon-Sacre-Anime.glb','griffon'),
'phénix céleste animé du CH6.glb':('CH6-Phenix-Celeste-Anime.glb','phenix')
}
def parse(p):
 b=p.read_bytes();assert b[:4]==b'glTF';n,t=struct.unpack_from('<I4s',b,12);assert t==b'JSON';j=json.loads(b[20:20+n]);k,t=struct.unpack_from('<I4s',b,20+n);assert t==b'BIN\0';return j,b[28+n:28+n+k]
def png_chunks(b):
 pos=8;chunks=[]
 while pos<len(b):
  n=struct.unpack_from('>I',b,pos)[0];t=b[pos+4:pos+8];chunks.append((t,b[pos+8:pos+8+n]));pos+=n+12
 return chunks
def png_build(chunks):
 b=bytearray(b'\x89PNG\r\n\x1a\n')
 for t,d in chunks:b+=struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
 return bytes(b)
def png_opt(b):
 old=png_chunks(b);ih=old[0][1];raw=b''.join(d for t,d in old if t==b'IDAT');best=raw
 # Deflate original filtered stream, preserve every ancillary chunk.
 plain=zlib.decompress(raw)
 for strategy in [zlib.Z_DEFAULT_STRATEGY,zlib.Z_FILTERED]:
  c=zlib.compressobj(9,zlib.DEFLATED,15,9,strategy);v=c.compress(plain)+c.flush()
  if len(v)<len(best):best=v
 im=Image.open(io.BytesIO(b));out=io.BytesIO();im.save(out,format='PNG',optimize=True,compress_level=9)
 alt=png_chunks(out.getvalue());candidate=b''.join(d for t,d in alt if t==b'IDAT')
 if alt[0][1]==ih and len(candidate)<len(best):best=candidate
 chunks=[];done=False
 for t,d in old:
  if t==b'IDAT':
   if not done:chunks.append((t,best));done=True
  else:chunks.append((t,d))
 nb=png_build(chunks)
 if len(nb)>=len(b):return b
 a=Image.open(io.BytesIO(nb));assert a.size==im.size and a.convert('RGBA').tobytes()==im.convert('RGBA').tobytes()
 return nb
def payload(j,b,i):
 v=j['bufferViews'][i];e=v.get('extensions',{}).get('EXT_meshopt_compression')
 if e:return b[e.get('byteOffset',0):e.get('byteOffset',0)+e['byteLength']]
 assert v['buffer']==0;return b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
# Each animation blends a source movement with new procedural quaternion tracks.
# Coordinates from source skeleton: X lateral, Y vertical, Z forward.
def motions(kind):
 # name, original animation, preset, intensity
 unique={
 'theon':[('quest_greeting','wave','greet',1),('quest_explain','point','explain',1),('quest_wait','idle','breathe',.75),('quest_reward','cheer','reward',.9),('lightning_cast','attack_energy','cast',1)],
 'boss':[('boss_intro','guard','intro',1),('thunder_charge','guard','cast',1.25),('thunder_slam','attack_melee','slam',1),('phase_rage','attack_energy','rage',1),('boss_defeat','defeat','defeat',.7)],
 'cerbere':[('cloud_guard','idle','alert',1),('alert_sniff','look','sniff',1),('cloud_roar','roar','roar',1),('rescue_joy','tail_wag','joy',1),('gentle_bow','crouch','bow',.9)],
 'cerf':[('divine_blessing','idle','bless',1),('alert_sniff','look','sniff',.8),('light_rear','jump','prance',.75),('rescue_joy','tail_wag','joy',.75),('gentle_bow','crouch','bow',.85)],
 'pegase':[('celestial_prance','jump','prance',1),('wing_celebrate','flap','wingjoy',1),('sky_patrol','fly','patrol',1),('gentle_bow','crouch','bow',1),('rescue_joy','tail_wag','joy',1)],
 'griffon':[('celestial_salute','look','bless',1),('wing_celebrate','flap','wingjoy',1),('sky_patrol','fly','patrol',1),('wing_shield','glide','shield',1),('rescue_joy','look','joy',1)],
 'phenix':[('solar_bloom','flap','wingjoy',1),('ember_hover','hover','hover',1),('wing_celebrate','glide','wingjoy',.7),('sky_patrol','fly','patrol',1),('rescue_joy','look','joy',1)]}
 return unique[kind]
def angles(style,t):
 q=math.sin(math.pi*t)**2;w=math.sin(2*math.pi*t);w2=math.sin(4*math.pi*t);p=math.sin(math.pi*t)
 D={}
 def add(n,x=0,y=0,z=0):D[n]=(x,y,z)
 if style=='greet':
  add('Head',-6*q,9*w,3*w);add('Chest',-4*q,7*q,0);add('UpperArm_L',-35*q,0,24*q);add('ForeArm_L',-42*q,0,9*w2);add('Hand_L',0,10*w2,16*w2)
 elif style=='explain':
  add('Head',-8*q,14*w,0);add('Chest',-4*q,11*w,0);add('UpperArm_R',-19*q,12*w,-16*q);add('ForeArm_R',-36*q,6*w,0);add('Hand_R',0,-16*w2,11*w2);add('Jaw',5*abs(w2)*q)
 elif style=='breathe':
  add('Chest',2.2*w,0,0);add('Head',3*w,8*w,0);add('Neck',-2*w,3*w,0);add('UpperArm_L',0,0,3*w);add('UpperArm_R',0,0,-3*w)
 elif style in ['cast','reward','intro','rage']:
  a={'cast':1,'reward':.8,'intro':.55,'rage':1.2}[style]
  add('Chest',-12*q*a,9*w,0);add('Head',-9*q,7*w,0)
  add('UpperArm_R',-42*q*a,0,-24*q*a);add('UpperArm_L',-42*q*a,0,24*q*a)
  add('ForeArm_R',-27*q,0,-9*w);add('ForeArm_L',-27*q,0,9*w)
  add('Hand_R',-10*w2,-12*q,0);add('Hand_L',-10*w2,12*q,0);add('Jaw',9*q)
 elif style=='slam':
  add('Spine',17*q,0,0);add('Chest',10*q,8*w,0);add('Head',-10*q,0,0);add('UpperArm_R',-60*p,0,-12*q);add('ForeArm_R',-16*q,0,0);add('Hand_R',8*w,0,0)
 elif style=='defeat':
  add('Head',18*t,0,7*t);add('Neck',5*t,0,0);add('Hand_R',12*t,0,0);add('Hand_L',12*t,0,0)
 elif style in ['alert','sniff','bless','bow','joy','roar','prance','patrol','hover','shield','wingjoy']:
  if style=='alert':
   add('Head',-5*q,15*w,0);add('Neck',-4*q,8*w,0);add('Ear_L',0,12*w,4*w);add('Ear_R',0,-12*w,-4*w);add('Tail',0,8*w,0)
  elif style=='sniff':
   add('Head',16*q,11*w,2*w);add('Neck',8*q,4*w,0);add('Ear_L',0,10*w,0);add('Ear_R',0,-10*w,0)
  elif style in ['bless','bow']:
   v=20 if style=='bow' else -12
   add('Head',v*q,3*w,0);add('Neck',v*.55*q,0,0);add('Chest',4*q,0,0);add('Tail',0,10*w,0);add('Wing_L',0,0,9*q);add('Wing_R',0,0,-9*q)
  elif style=='joy':
   add('Head',-10*q,7*w,0);add('Neck',-6*q,0,0);add('Tail',0,23*w2,10*w);add('TailTip',0,18*w2,0);add('Wing_L',0,0,11*w);add('Wing_R',0,0,-11*w)
  elif style=='roar':
   add('Head',-14*q,0,0);add('Neck',-8*q,0,0);add('Jaw',28*q,0,0);add('Tail',0,10*w,0)
  elif style=='prance':
   add('Head',-8*q,0,0);add('Neck',-11*q,0,0);add('Tail',0,12*w,0);add('Ear_L',0,8*w,0);add('Ear_R',0,-8*w,0)
  elif style in ['patrol','hover']:
   # retain the original wing gait; add a scanning head and balance movements
   add('Head',3*w,9*w,3*w);add('Neck',2*w,4*w,0);add('Tail',0,9*w,4*w);add('TailTip',0,7*w,0)
  else:
   sign=1 if style=='wingjoy' else -1
   add('Wing_L',0,0,sign*24*q+9*w);add('Wing_R',0,0,-sign*24*q-9*w)
   add('WingWrist_L',0,0,12*w);add('WingWrist_R',0,0,-12*w);add('WingTip_L',0,0,10*w2);add('WingTip_R',0,0,-10*w2)
   add('Head',-8*q,4*w,0);add('Tail',0,8*w,0)
 return D
def process(src,output):
 srcj,srcb=parse(src);j=copy.deepcopy(srcj);b=bytearray();dedup={};stats={}
 image_views={im['bufferView'] for im in j.get('images',[])}
 def put(data):
  if data in dedup:return dedup[data]
  while len(b)%4:b.append(0)
  pos=len(b);b.extend(data);dedup[data]=pos;return pos
 for i,v in enumerate(j['bufferViews']):
  data=payload(srcj,srcb,i);e=v.get('extensions',{}).get('EXT_meshopt_compression')
  if i in image_views:
   assert not e
   new=png_opt(data);stats['texture_bytes_before']=len(data);stats['texture_bytes_after']=len(new);data=new
  off=put(data)
  if e:e['byteOffset']=off;e['byteLength']=len(data)
  else:v['byteOffset']=off;v['byteLength']=len(data)
 # Compact accessors and view definitions when exact, including identical source animation time arrays.
 # Keep the existing accessor and view indices, since aliases of existing streams are lossless and safe.
 def accessor(arr,typ):
  arr=np.asarray(arr,dtype='<f4');data=arr.tobytes();off=put(data)
  for i,v in enumerate(j['bufferViews']):
   if v.get('buffer')==0 and not v.get('extensions') and v.get('byteOffset')==off and v['byteLength']==len(data):break
  else:
   i=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data)})
  d={'bufferView':i,'componentType':5126,'count':len(arr),'type':typ}
  if typ=='SCALAR':d['min']=[float(arr.min())];d['max']=[float(arr.max())]
  for k,a in enumerate(j['accessors']):
   if a==d:return k
  j['accessors'].append(d);return len(j['accessors'])-1
 name,kind=NAMES[src.name];nodes={n.get('name'):i for i,n in enumerate(j['nodes'])};base={a['name']:a for a in srcj['animations']}
 for title,source,style,intensity in motions(kind):
  original=base[source];duration=max(srcj['accessors'][s['input']]['max'][0] for s in original['samplers'])
  ts=np.linspace(0,duration,max(8,round(duration*14)+1),dtype=np.float32);time=accessor(ts,'SCALAR')
  motion=[angles(style,float(t/duration)) for t in ts]
  ns=set().union(*(m.keys() for m in motion))&nodes.keys()
  channels=[];samplers=[]
  for ch in original['channels']:
   if ch['target']['path']=='rotation' and ch['target']['node'] in [nodes[n] for n in ns]:continue
   c=copy.deepcopy(ch);c['sampler']=len(samplers);samplers.append(copy.deepcopy(original['samplers'][ch['sampler']]));channels.append(c)
  for n in sorted(ns):
   aa=np.array([m.get(n,(0,0,0)) for m in motion])*intensity
   q=Rotation.from_euler('xyz',aa,degrees=True).as_quat()
   rest=Rotation.from_quat(j['nodes'][nodes[n]].get('rotation',[0,0,0,1]))
   q=(rest*Rotation.from_quat(q)).as_quat()
   o=accessor(q,'VEC4');samplers.append({'input':time,'output':o,'interpolation':'LINEAR'});channels.append({'sampler':len(samplers)-1,'target':{'node':nodes[n],'path':'rotation'}})
  j['animations'].append({'name':title,'samplers':samplers,'channels':channels})
 while len(b)%4:b.append(0)
 j['buffers'][0]['byteLength']=len(b)
 # Guarantee original mesh, materials, nodes, skins and animations exactly unchanged.
 for key in ['meshes','nodes','skins','materials','textures','images','animations','accessors']:
  assert j[key][:len(srcj[key])]==srcj[key],key
 for i in range(len(srcj['bufferViews'])):
  orig=payload(srcj,srcb,i);now=payload(j,b,i)
  if i in image_views:
   a=Image.open(io.BytesIO(orig));c=Image.open(io.BytesIO(now))
   assert a.size==c.size and a.convert('RGBA').tobytes()==c.convert('RGBA').tobytes()
  else:assert orig==now,i
 js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' ' *((-len(js))%4);data=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(b))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(b),b'BIN\0')+b
 dst=output/name;dst.write_bytes(data);parse(dst)
 result=dict(name=name,source=src.name,before=src.stat().st_size,after=len(data),original_animations=len(srcj['animations']),animations=len(j['animations']),new_animations=[m[0] for m in motions(kind)],bones=len(j['skins'][0]['joints']),sha256=hashlib.sha256(data).hexdigest(),lossless_meshopt=True,lossless_texture_pixels=True,**stats)
 print(json.dumps(result,ensure_ascii=False),flush=True);return result
if __name__=='__main__':
 root=P(sys.argv[1]);out=P(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
 with ThreadPoolExecutor(max_workers=4) as e: results=list(e.map(lambda p:process(p,out),[root/f for f in NAMES]))
 (out/'CH6-registre-optimisation.json').write_text(json.dumps(results,ensure_ascii=False,indent=2))
