"""Rebuild CH7 assets from the eight originals. Python 3 + numpy, scipy, Pillow, g++.
Usage: python tools/animate_ch7.py /path/to/originals [--out assets/glb]
The geometry is not simplified. Original animation curves are preserved byte-for-byte
after decompression. All RGBA pixels are preserved. Two large PNGs become lossless WebP (including hidden RGBA).
"""
from pathlib import Path
import argparse,ctypes,hashlib,io,json,struct,subprocess,tempfile,copy,math
from PIL import Image,PngImagePlugin
import numpy as np
from scipy.spatial.transform import Rotation
ROOT=Path(__file__).resolve().parents[1]
EXT='EXT_meshopt_compression'
ASSETS=[
 ('objets','Levier-Perdu',None,0),
 ('celui','Conducteur',None,0),
 ('bison','Bison-de-Cuivre','copper_stamp',.73),
 ('blairo','Blaireau-Magnetique','magnetic_sniff',.87),
 ('boss','Boss-de-la-Gare',None,.8),
 ('loutre','Loutre-des-Aiguillages','switch_play',1.14),
 ('lynx','Lynx-des-Signaux','signal_scan',.96),
 ('mante','Mante-Metallique','metal_guard',1.04)]
def digest(b):return hashlib.sha256(b).hexdigest()
def loadfile(path):
 b=path.read_bytes()
 magic,vers,size,n,typ=struct.unpack_from('<4sIII4s',b)
 assert (magic,vers,size,typ)==(b'glTF',2,len(b),b'JSON')
 k,bin_type=struct.unpack_from('<I4s',b,20+n)
 assert bin_type==b'BIN\0' and k==len(b)-28-n
 return json.loads(b[20:20+n]),b[28+n:]
def savefile(path,j,raw):
 j['buffers'][0]['byteLength']=len(raw)
 raw=bytes(raw)+b'\0'*(-len(raw)%4)
 js=json.dumps(j,separators=(',',':'),ensure_ascii=False,allow_nan=False).encode()
 js+=b' '*(-len(js)%4)
 path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(raw)+28+len(js),len(js),b'JSON')+js+struct.pack('<I4s',len(raw),b'BIN\0')+raw)
def getlib(tmp):
 src=ROOT/'tools/meshoptimizer'
 shared=tmp/'opt.so'
 subprocess.run(['g++','-std=c++11','-O2','-fPIC','-shared','-o',str(shared),*[str(src/f) for f in ('indexcodec.cpp','vertexcodec.cpp','vertexfilter.cpp')]],check=True)
 lib=ctypes.CDLL(str(shared));s=ctypes.c_size_t;p=ctypes.c_void_p
 for fun in [lib.meshopt_decodeVertexBuffer,lib.meshopt_decodeIndexSequence,lib.meshopt_decodeIndexBuffer]:
  fun.restype=ctypes.c_int;fun.argtypes=[p,s,s,p,s]
 for fun in [lib.meshopt_encodeVertexBuffer,lib.meshopt_encodeIndexSequence]:
  fun.restype=s;fun.argtypes=[p,s,p,s,s] if fun==lib.meshopt_encodeVertexBuffer else [p,s,p,s]
 lib.meshopt_encodeVertexVersion(0)
 return lib
def sliced(v,raw):
 e=v.get('extensions',{}).get(EXT,v)
 s=e.get('byteOffset',0);assert e['buffer']==0 and s+e['byteLength']<=len(raw)
 return raw[s:s+e['byteLength']]
def decoded(v,raw,lib):
 data=sliced(v,raw)
 if EXT not in v.get('extensions',{}):return data
 e=v['extensions'][EXT];assert e.get('filter','NONE')=='NONE'
 buf=ctypes.create_string_buffer(v['byteLength'])
 func={'ATTRIBUTES':lib.meshopt_decodeVertexBuffer,'INDICES':lib.meshopt_decodeIndexSequence,'TRIANGLES':lib.meshopt_decodeIndexBuffer}[e['mode']]
 assert func(buf,e['count'],e['byteStride'],data,len(data))==0
 return buf.raw
def codec(data,stride,lib,mode='ATTRIBUTES'):
 assert len(data)%stride==0
 count=len(data)//stride
 dest=ctypes.create_string_buffer(len(data)*2+2048)
 if mode=='ATTRIBUTES':n=lib.meshopt_encodeVertexBuffer(dest,len(dest),data,count,stride)
 else:n=lib.meshopt_encodeIndexSequence(dest,len(dest),data,count)
 assert n>0
 return dest.raw[:n]
def png_copy(source,cache,webp=False):
 im=Image.open(io.BytesIO(source)); assert im.mode=='RGBA'
 if webp and cache:cache=cache.with_suffix('.webp')
 p=PngImagePlugin.PngInfo()
 if 'srgb' in im.info:p.add(b'sRGB',bytes([im.info['srgb']]))
 if cache and cache.is_file():encoded=cache.read_bytes()
 else:
  out=io.BytesIO()
  if webp:im.save(out,format='WEBP',lossless=True,exact=True,method=6,quality=100)
  else:im.save(out,format='PNG',optimize=True,compress_level=9,pnginfo=p)
  encoded=out.getvalue()
  if cache:cache.parent.mkdir(parents=True,exist_ok=True);cache.write_bytes(encoded)
 before=im.tobytes();check=Image.open(io.BytesIO(encoded))
 assert im.size==check.size and im.mode==check.mode and (webp or im.info.get('srgb')==check.info.get('srgb'))
 assert check.tobytes()==before
 return (encoded if webp else min([source,encoded],key=len)),digest(before)
class Rebuild:
 def __init__(self,path,lib,cache):
  self.lib=lib;self.old,self.raw=loadfile(path);self.j=copy.deepcopy(self.old);self.out=bytearray();self.fallback=0
  self.j['bufferViews']=[];self.j['accessors']=[];self.memo={};self.acc_memo={}
  self.j['buffers']=[dict(byteLength=0),dict(byteLength=0,extensions={EXT:dict(fallback=True)})]
  for k in ('extensionsUsed','extensionsRequired'):
   if EXT not in self.j.setdefault(k,[]):self.j[k].append(EXT)
  image=self.j['images'][0]['bufferView']
  self.webp=path.stem.split(' ')[0] in ('boss','blairo')
  if self.webp:
   for k in ('extensionsUsed','extensionsRequired'):self.j[k].append('EXT_texture_webp')
   self.j['images'][0]['mimeType']='image/webp'
   for tex in self.j['textures']:tex.setdefault('extensions',{})['EXT_texture_webp']={'source':tex.pop('source')}
  self.vmap={};self.amap={}
  for i,v in enumerate(self.old['bufferViews']):
   e=v.get('extensions',{}).get(EXT,{})
   dat=sliced(v,self.raw)
   if i==image:
    self.texture_before=len(dat);dat,self.pixel_hash=png_copy(dat,cache,self.webp);self.texture_after=len(dat)
   # For uncompressed vertex buffers of the original lever use the same lossless
   # encoder as for its generated joint indices and weights. Keep the index order.
   if e:idx=self.view(dat,e['byteStride'],e['mode'],v.get('target'),original=e)
   elif v.get('target') in [34962,34963]:
    a=next(a for a in self.old['accessors'] if a['bufferView']==i)
    stride=v['byteLength']//a['count'];mode='ATTRIBUTES' if v['target']==34962 else 'INDICES'
    idx=self.view(dat,stride,mode,v['target'])
   else:idx=self.view(dat)
   self.vmap[i]=idx
  self.j['images'][0]['bufferView']=self.vmap[image]
  for i,a in enumerate(self.old['accessors']):
   a=copy.deepcopy(a);a['bufferView']=self.vmap[a['bufferView']];self.amap[i]=self.accessor(a)
  for m in self.j['meshes']:
   for p in m['primitives']:
    assert 'targets' not in p
    p['indices']=self.amap[p['indices']]
    p['attributes']={k:self.amap[v] for k,v in p['attributes'].items()}
  for skin in self.j.get('skins',[]):skin['inverseBindMatrices']=self.amap[skin['inverseBindMatrices']]
  for a in self.j.get('animations',[]):
   for s in a['samplers']:
    for k in ('input','output'):s[k]=self.amap[s[k]]
  self.j.setdefault('animations',[])
  self.existing=len(self.j['animations'])
  self.node={n['name']:i for i,n in enumerate(self.j['nodes'])}
 def view(self,data,stride=0,mode='ATTRIBUTES',target=None,original=None):
  count=0
  if stride:
   assert mode in ('ATTRIBUTES','INDICES')
   if original:
    count=original['count'];assert original.get('filter','NONE')=='NONE'
   else:
    count=len(data)//stride;data=codec(data,stride,self.lib,mode)
  k=(digest(data),stride,count,mode,target)
  if k in self.memo:return self.memo[k]
  self.out.extend(b'\0'*(-len(self.out)%4));offset=len(self.out);self.out.extend(data)
  if stride:
   self.fallback+=-self.fallback%4
   e=dict(buffer=0,byteOffset=offset,byteLength=len(data),byteStride=stride,count=count,mode=mode,filter='NONE')
   view=dict(buffer=1,byteOffset=self.fallback,byteLength=count*stride,extensions={EXT:e})
   self.fallback+=count*stride
  else:view=dict(buffer=0,byteOffset=offset,byteLength=len(data))
  if target:view['target']=target
  j=len(self.j['bufferViews']);self.j['bufferViews'].append(view);self.memo[k]=j;return j
 def accessor(self,a):
  key=json.dumps(a,sort_keys=True)
  if key in self.acc_memo:return self.acc_memo[key]
  j=len(self.j['accessors']);self.j['accessors'].append(a);self.acc_memo[key]=j;return j
 def array(self,arr,dtype='float',target=None,kind=None):
  arr=np.asarray(arr,dtype={'float':'<f4','byte':'u1','ushort':'<u2'}[dtype])
  if arr.ndim==1:arr=arr[:,None]
  assert np.all(np.isfinite(arr))
  typ=kind or {1:'SCALAR',3:'VEC3',4:'VEC4',16:'MAT4'}[arr.shape[1]]
  a=dict(componentType={'float':5126,'byte':5121,'ushort':5123}[dtype],type=typ,count=len(arr))
  if target is not None:a['bufferView']=self.view(arr.tobytes(),arr.shape[1]*arr.dtype.itemsize,'ATTRIBUTES',target)
  else:a['bufferView']=self.view(arr.tobytes())
  if typ=='SCALAR':a.update(min=[float(arr.min())],max=[float(arr.max())])
  return self.accessor(a)
 def clip(self,name,duration,moves,displacement=None,loop=True):
  # Interpolate time-weighted action curves in quaternions. Timing remains per
  # performance rather than uniform speed copies of another clip.
  count=max(22,round(duration*22)+1)
  t=np.linspace(0,1,count);times=self.array(t*duration)
  clip=dict(name=name,channels=[],samplers=[],extras={'loop':loop})
  def track(node,path,data):
   if node not in self.node:return
   acc=self.array(data)
   clip['channels'].append(dict(sampler=len(clip['samplers']),target=dict(node=self.node[node],path=path)))
   clip['samplers'].append(dict(input=times,output=acc,interpolation='LINEAR'))
  for node,angles in moves.items():
   if node not in self.node:continue
   euler=np.array([angles(x) for x in t],dtype=float)
   assert euler.shape==(count,3)
   quat=Rotation.from_euler('xyz',euler,degrees=True).as_quat()
   for k in range(1,len(quat)):
    if np.dot(quat[k],quat[k-1])<0:quat[k]*=-1
   assert np.allclose(np.linalg.norm(quat,axis=1),1)
   track(node,'rotation',quat)
  if displacement:
   for n,func in displacement.items():
    rest=np.array(self.j['nodes'][self.node[n]].get('translation',[0.,0.,0.]))
    track(n,'translation',np.array([rest+func(x) for x in t]))
  assert clip['channels'];self.j['animations'].append(clip)
 def lever(self):
  j=self.j;mesh=j['meshes'][0]['primitives'][0];num=j['accessors'][mesh['attributes']['POSITION']]['count']
  pos=np.frombuffer(decoded(self.old['bufferViews'][0],self.raw,self.lib),'<f4').reshape(num,3)
  # The lever and base are connected in the source. A narrow feathered hinge
  # moves only the handle without cutting triangles or introducing a seam.
  pivot=[.004,-.046,.151]
  weights=np.clip((pos[:,1]+.067)/.043,0.,1.);weights=weights**2*(3.-2.*weights)
  weights*=np.clip((pos[:,2]-.070)/.040,0.,1.)
  weights*=np.clip((.074-np.abs(pos[:,0]-.004))/.029,0.,1.)
  weights[pos[:,1]>=.0]=1
  assert (weights[pos[:,1]<-.1]==0).all() and (weights[pos[:,1]>.08]==1).all()
  joints=np.zeros((num,4),'u1');joints[:,1]=1;w=np.zeros((num,4),'<f4');w[:,1]=weights;w[:,0]=1-w[:,1]
  assert np.allclose(w.sum(1),1)
  mesh['attributes']['JOINTS_0']=self.array(joints,'byte',34962)
  mesh['attributes']['WEIGHTS_0']=self.array(w,'float',34962)
  rest=np.eye(4);hinge=np.eye(4);hinge[:3,3]=-np.array(pivot)
  inv=self.array(np.array([rest.T.reshape(-1),hinge.T.reshape(-1)]))
  j['nodes']=[dict(name='LevierPerdu',children=[1,3]),dict(name='Socle',children=[2],rotation=[0,0,0,1]),dict(name='Manche',translation=pivot,rotation=[0,0,0,1]),dict(name='Mecanisme',mesh=0,skin=0)]
  self.node={n['name']:i for i,n in enumerate(j['nodes'])}
  j['skins']=[dict(name='AxeDuLevier',joints=[1,2],skeleton=1,inverseBindMatrices=inv)]
  j['scenes'][j.get('scene',0)]['nodes']=[0]
  def arm(a):return {'Manche':lambda t:(a(t),0,0)}
  self.clip('lever_idle',3.3,arm(lambda t:1.04*wave(t,2)),{'Socle':lambda t:[0,.035*pulse(t,0,.52,1),0]})
  self.clip('lever_collect',.75,{**arm(lambda t:-7*pulse(t,.05,.46,.88)),'Socle':lambda t:(0,58*ease(t,.04,.96),0)}, {'Socle':lambda t:[0,.21*ease(t,0,.96),0]},False)
  self.clip('lever_pull',1.6,arm(lambda t:3.2*pulse(t,.08,.23,.39)-46*ease(t,.25,.71)+3.6*pulse(t,.70,.79,.88)-1.4*pulse(t,.82,.91,.98)),{'Socle':lambda t:[0,0,0]},False)
  self.clip('lever_engaged',2.,arm(lambda t:-46+.14*wave(t,4)),{'Socle':lambda t:[0,0,0]})
 def write(self,path):
  self.j['buffers'][1]['byteLength']=self.fallback
  savefile(path,self.j,self.out)
  j,b=loadfile(path);v=j['bufferViews'];old=self.old
  # Independently decode and compare every original non-image view, including
  # geometry, skin and original clips. Validate names, channel associations,
  # copied sampler data and all newly generated binary byte ranges.
  for i,a in enumerate(old['bufferViews']):
   if i==old['images'][0]['bufferView']:continue
   assert decoded(a,self.raw,self.lib)==decoded(v[self.vmap[i]],b,self.lib),(path,i)
  for before,after in zip(old.get('animations',[]),j['animations']):
   assert before['name']==after['name'] and before['channels']==after['channels']
   for s,q in zip(before['samplers'],after['samplers']):
    assert self.amap[s['input']]==q['input'] and self.amap[s['output']]==q['output']
  for view in v:assert len(decoded(view,b,self.lib))==view['byteLength']
  for a in j['animations'][self.existing:]:
   assert any(np.ptp(np.frombuffer(decoded(v[j['accessors'][s['output']]['bufferView']],b,self.lib),'<f4').reshape(j['accessors'][s['output']]['count'],-1),axis=0).max()>1e-5 for s in a['samplers'])
  assert digest(Image.open(io.BytesIO(sliced(v[j['images'][0]['bufferView']],b))).tobytes())==self.pixel_hash
def ease(t,a,b):
 u=max(0.,min(1.,(t-a)/(b-a)));return u*u*(3-2*u)
def pulse(t,a,m,b):return ease(t,a,m)*(1-ease(t,m,b))
def wave(t,n=1,phi=0):return math.sin(2*math.pi*(n*t+phi))
def body(clip,duration,poses,dy=None,loop=False):
 clipname=clip[1]
 clip[0].clip(clipname,duration,poses,{'Hips':lambda t:[0.,dy(t),0.]} if dy else None,loop)
def animals(o,kind,special,speed):
 # Small creatures scan and react quickly. The bison plants its hooves and
 # the otter uses a much wider tail sweep. Roll and yaw are staggered.
 gain={'bison':.64,'blairo':.85,'lynx':1.06,'mante':.86,'loutre':1.02}[kind]
 tail={'bison':3.5,'blairo':3.,'lynx':6.2,'mante':.4,'loutre':8.5}[kind]
 o.clip('station_idle',3.65/speed,{
  'Neck':lambda t:(gain*(1.9*wave(t,2)-.8),gain*4.5*wave(t),0),
  'Chest':lambda t:(.85*wave(t,2,-.12),0,.60*gain*wave(t)),
  'Head':lambda t:(gain*1.1*wave(t,2,.07),gain*5*wave(t,1,.065),2*gain*wave(t,1,.27)),
  'Tail':lambda t:(.32*tail*wave(t,2),tail*wave(t,2,.15),0),
  'TailTip':lambda t:(.30*tail*wave(t,2,-.16),tail*.8*wave(t,2,-.16),0),
  'Ear_L':lambda t:(0,1.3*wave(t,2),-7*pulse(t,.32,.38,.45)),
  'Ear_R':lambda t:(0,1.3*wave(t,2),7*pulse(t,.39,.45,.53)),
  'Jaw':lambda t:(.7+.65*wave(t,2),0,0),
  'LidUpper_L':lambda t:(6*pulse(t,.58,.61,.65),0,0),
  'LidUpper_R':lambda t:(6*pulse(t,.58,.61,.65),0,0)})
 up=lambda t:pulse(t,.01,.21,1)
 catch=lambda t:pulse(t,.16,.34,.7)-.6*pulse(t,.5,.75,.98)
 o.clip('alert_rail',2.1/speed,{
  'Neck':lambda t:(-5.3*gain*up(t),7.8*gain*catch(t),0),
  'Head':lambda t:(-3.1*gain*up(t),8.0*gain*catch(t),-4.1*gain*up(t)),
  'Tail':lambda t:(tail*.72*up(t),tail*.7*catch(t),0),
  'Ear_L':lambda t:(-6*up(t),5*up(t),-6*up(t)),
  'Ear_R':lambda t:(-6*up(t),-5*up(t),6*up(t)),
  'Chest':lambda t:(-1.6*gain*up(t),.75*catch(t),0)},loop=False)
 bow=lambda t:pulse(t,.03,.45,.99)
 o.clip('gentle_bow',2.05/speed,{
  'Neck':lambda t:(8.2*gain*bow(t),0,0),
  'Head':lambda t:(6.0*gain*pulse(t,.11,.52,.99),0,-1.7*bow(t)),
  'Spine':lambda t:(1.3*bow(t),0,0),
  'Chest':lambda t:(2.0*gain*bow(t),0,0),
  'Tail':lambda t:(tail*.6*bow(t),tail*.75*wave(t)*bow(t),0)},loop=False)
 anticipation=lambda t:pulse(t,.0,.13,.26)
 jump=lambda t:pulse(t,.18,.38,.64)
 hit=lambda t:pulse(t,.54,.66,.85)
 rise={'bison':.023,'blairo':.035,'mante':.048,'lynx':.073,'loutre':.064}[kind]
 o.clip('rescue_joy',1.72/speed,{
  'Chest':lambda t:(gain*(2.5*anticipation(t)-3.5*jump(t)+1.8*hit(t)),0,0),
  'Head':lambda t:(gain*(4*anticipation(t)-6.5*jump(t)+3*hit(t)),2.9*gain*wave(t,2)*bow(t),-3.5*gain*jump(t)),
  'Neck':lambda t:(-5*gain*jump(t),0,0),
  'Jaw':lambda t:(2.7*jump(t),0,0),
  'ForeUpper_L':lambda t:(-8*jump(t),0,1.8*jump(t)),
  'ForeLower_L':lambda t:(10*jump(t),0,0),
  'ForeUpper_R':lambda t:(-6*jump(t),0,-1.8*jump(t)),
  'ForeLower_R':lambda t:(8.5*jump(t),0,0),
  'Tail':lambda t:(tail*.4*jump(t),tail*1.1*wave(t,3)*bow(t),0),
  'TailTip':lambda t:(tail*.2*jump(t),tail*wave(t,3,-.17)*bow(t),0)
 },{'Hips':lambda t:[0.,rise*jump(t)-.009*(anticipation(t)+hit(t)),0.]},False)
 if kind=='bison':
  stomp=lambda t:pulse(t,.10,.41,.58)+.58*pulse(t,.61,.76,.88)
  o.clip(special,2.4,{'ForeUpper_R':lambda t:(-14*stomp(t),0,0),'ForeLower_R':lambda t:(22*stomp(t),0,0),'ForePaw_R':lambda t:(-5*stomp(t),0,0),'Chest':lambda t:(-1.6*stomp(t),0,.9*stomp(t)),'Head':lambda t:(7*pulse(t,.36,.61,.79)+4*pulse(t,.75,.89,1),2*stomp(t),0)},loop=False)
 elif kind=='blairo':
  o.clip(special,2.8,{'Head':lambda t:((5+2.6*wave(t,4))*bow(t),9*wave(t)*bow(t),0),'Neck':lambda t:(7*bow(t),4*wave(t)*bow(t),0),'Chest':lambda t:(2*bow(t),0,0),'Tail':lambda t:(4*bow(t),4.6*wave(t,2)*bow(t),0),'Ear_L':lambda t:(-5*pulse(t,.43,.48,.56),0,0)},loop=False)
 elif kind=='loutre':
  o.clip(special,2.65,{'Head':lambda t:(-4.2*bow(t),4.6*wave(t)*bow(t),-7*wave(t)*bow(t)),'Neck':lambda t:(-3*bow(t),0,-3*wave(t)*bow(t)),'Tail':lambda t:(5*wave(t,2)*bow(t),12*wave(t,2)*bow(t),0),'TailTip':lambda t:(0,9*wave(t,2,-.22)*bow(t),0),'ForeUpper_L':lambda t:(-10*pulse(t,.08,.28,.52),0,2*bow(t)),'ForeLower_L':lambda t:(14*pulse(t,.08,.28,.52),0,0)},loop=False)
 elif kind=='lynx':
  scan=lambda t:pulse(t,.02,.22,.46)-pulse(t,.40,.65,.95)
  o.clip(special,2.9,{'Head':lambda t:(-3.9*bow(t),10*scan(t),3*scan(t)),'Neck':lambda t:(-2*bow(t),8*scan(t),0),'Ear_L':lambda t:(4*scan(t),7*scan(t),-6*pulse(t,.16,.22,.30)),'Ear_R':lambda t:(-4*scan(t),7*scan(t),6*pulse(t,.57,.63,.74)),'Tail':lambda t:(0,7*wave(t,2)*bow(t),0)},loop=False)
 else:
  fold=lambda t:pulse(t,.02,.36,.98)+.15*pulse(t,.46,.54,.62)
  o.clip(special,2.25,{'ForeUpper_L':lambda t:(-8*fold(t),-4*fold(t),7*fold(t)),'ForeUpper_R':lambda t:(-8*fold(t),4*fold(t),-7*fold(t)),'ForeLower_L':lambda t:(4*fold(t),0,-8*fold(t)),'ForeLower_R':lambda t:(4*fold(t),0,8*fold(t)),'Spine':lambda t:(-2.0*fold(t),0,0),'Head':lambda t:(0,8*wave(t)*fold(t),-4*fold(t))},loop=False)
def conductor(o):
 # Authored in the original +Z-facing skeleton. The resting forearms are
 # already spread, so the greeting and pull use opposing shoulder rotations.
 def neutral(t):return (.7*wave(t),0,0)
 def explain(t):return pulse(t,0,.26,.62)+.8*pulse(t,.42,.67,1.)
 def talk(t):return 2.4*(wave(t,7)+1)*math.sin(math.pi*t)
 def high(t):return pulse(t,.0,.29,1)
 o.clip('quest_wait',4.4,{'Spine':lambda t:(.8*wave(t,2),1.2*wave(t),0),'Chest':lambda t:(.95*wave(t,2,-.2),0,0),'Head':lambda t:(1.9*wave(t,2),8*wave(t),1.2*wave(t)),'UpperArm_R':lambda t:(-1.5*wave(t),0,14+2.4*wave(t,2)),'UpperArm_L':lambda t:(1.5*wave(t),0,-14-2.4*wave(t,2)),'ForeArm_R':lambda t:(-5+2*wave(t,2),0,7),'ForeArm_L':lambda t:(-5-2*wave(t,2),0,-7),'LidUpper_R':lambda t:(8*pulse(t,.62,.65,.69),0,0),'LidUpper_L':lambda t:(8*pulse(t,.62,.65,.69),0,0)})
 o.clip('quest_greeting',2.2,{'Head':lambda t:(5*pulse(t,.14,.27,.54),3*high(t),-2*high(t)),'Chest':lambda t:(2.4*high(t),-4.5*high(t),0),'UpperArm_R':lambda t:(-14*high(t),2*high(t),-24*high(t)),'ForeArm_R':lambda t:(-21*high(t),7*high(t),-26*high(t)),'Hand_R':lambda t:(0,-8*high(t),13*wave(t,3)*high(t)),'Jaw':lambda t:(talk(t)*.5,0,0)},loop=False)
 o.clip('quest_explain',3.7,{'Spine':lambda t:(1.3*explain(t),-3.4*wave(t)*explain(t),0),'Chest':lambda t:(1.8*explain(t),-3.4*wave(t)*explain(t),0),'Head':lambda t:(3.3*wave(t,3)*explain(t),8*wave(t)*explain(t),1.5*explain(t)),'Jaw':lambda t:(talk(t),0,0),'UpperArm_L':lambda t:(-9*explain(t),-6*explain(t),9*explain(t)),'ForeArm_L':lambda t:(-17*high(t),-5*high(t),11*high(t)),'Hand_L':lambda t:(2*explain(t),4*wave(t)*explain(t),6*high(t)),'UpperArm_R':lambda t:(-12*high(t),7*high(t),-6*explain(t)),'ForeArm_R':lambda t:(-13*explain(t),3*high(t),-5*explain(t))},loop=False)
 grab=lambda t:ease(t,.0,.27)*(1-ease(t,.79,1.))
 pull=lambda t:ease(t,.25,.71)*(1-ease(t,.79,1.))
 poses={'Spine':lambda t:(6*grab(t)-7*pull(t),4*grab(t),0),'Chest':lambda t:(6*grab(t)-5*pull(t),5*grab(t),0),'Head':lambda t:(8*grab(t),-6*grab(t),-2*grab(t)),'UpperArm_R':lambda t:(-33*grab(t)+22*pull(t),8*grab(t),22*grab(t)),'ForeArm_R':lambda t:(-19*grab(t)-6*pull(t),12*grab(t),13*grab(t)),'Hand_R':lambda t:(-7*grab(t)+10*pull(t),4*grab(t),-4*grab(t)),'UpperArm_L':lambda t:(7*grab(t),-3*grab(t),-13*grab(t))}
 for n in ('IndexBase_R','MiddleBase_R','RingBase_R','LittleBase_R'):
  poses[n]=lambda t:(18*grab(t),0,-4*grab(t))
 o.clip('lever_pull',1.6,poses,loop=False)
 o.clip('departure_signal',2.65,{'UpperArm_L':lambda t:(-20*high(t),-3*high(t),32*high(t)),'ForeArm_L':lambda t:(-22*high(t),-4*high(t),14*high(t)),'Hand_L':lambda t:(2*high(t),0,11*wave(t,3)*high(t)),'UpperArm_R':lambda t:(-5*high(t),1*high(t),14*high(t)),'Head':lambda t:(-5*high(t),14*high(t),0),'Chest':lambda t:(-2*high(t),5*high(t),0),'Jaw':lambda t:(4*high(t),0,0)},loop=False)
def boss(o):
 roar=lambda t:pulse(t,.12,.43,.88)
 charge=lambda t:ease(t,.05,.69)
 slam=lambda t:pulse(t,.13,.38,.67)
 settle=lambda t:pulse(t,.55,.69,.97)
 o.clip('boss_intro',2.5,{'Head':lambda t:(-8*roar(t),7*wave(t)*roar(t),2*roar(t)),'Neck':lambda t:(-6*roar(t),0,0),'Chest':lambda t:(-2.7*roar(t),0,0),'Jaw':lambda t:(8*roar(t),0,0),'ForeUpper_R':lambda t:(-8*pulse(t,.0,.23,.37),0,0),'ForeLower_R':lambda t:(13*pulse(t,.0,.23,.37),0,0),'Tail':lambda t:(0,5*wave(t,3)*roar(t),0)},loop=False)
 o.clip('brake_charge',1.25,{'Head':lambda t:(8*charge(t),1.3*wave(t,5)*charge(t),0),'Neck':lambda t:(4*charge(t),0,0),'Spine':lambda t:(1.7*charge(t),0,0),'Chest':lambda t:(2.2*charge(t),0,0),'ForeUpper_L':lambda t:(-6*charge(t),0,0),'ForeUpper_R':lambda t:(-6*charge(t),0,0),'ForeLower_L':lambda t:(9*charge(t),0,0),'ForeLower_R':lambda t:(9*charge(t),0,0),'Tail':lambda t:(4*charge(t),3*wave(t,3)*charge(t),0)}, {'Hips':lambda t:[0,-.013*charge(t),-.013*charge(t)]},False)
 o.clip('rail_slam',1.1,{'Head':lambda t:(8*(1-ease(t,0,.5))-12*slam(t)+5*settle(t),0,0),'Neck':lambda t:(4*(1-ease(t,0,.5))-6*slam(t)+3*settle(t),0,0),'Chest':lambda t:(2*(1-ease(t,0,.5))-3*slam(t)+2*settle(t),0,0),'Jaw':lambda t:(5*slam(t),0,0),'ForeUpper_L':lambda t:(-12*slam(t),0,0),'ForeUpper_R':lambda t:(-12*slam(t),0,0),'ForeLower_L':lambda t:(16*slam(t),0,0),'ForeLower_R':lambda t:(16*slam(t),0,0)}, {'Hips':lambda t:[0,.017*slam(t)-.015*settle(t),.026*slam(t)]},False)
 o.clip('phase_rage',1.9,{'Head':lambda t:(-6*roar(t),7*wave(t,3)*roar(t),2.6*wave(t,3)*roar(t)),'Neck':lambda t:(-4*roar(t),4*wave(t,3,-.1)*roar(t),0),'Chest':lambda t:(-2.5*roar(t),2.5*wave(t,3)*roar(t),0),'Tail':lambda t:(4*roar(t),7*wave(t,3)*roar(t),0),'Jaw':lambda t:(8*roar(t),0,0)},loop=False)
 down=lambda t:ease(t,.12,.88)
 o.clip('boss_defeat',2.0,{'Head':lambda t:(12*down(t),-6*down(t),8*down(t)),'Neck':lambda t:(7*down(t),0,0),'Chest':lambda t:(4*down(t),0,2*down(t)),'ForeUpper_R':lambda t:(-17*down(t),0,0),'ForeUpper_L':lambda t:(-17*down(t),0,0),'ForeLower_R':lambda t:(28*down(t),0,0),'ForeLower_L':lambda t:(28*down(t),0,0),'HindUpper_L':lambda t:(9*down(t),0,0),'HindUpper_R':lambda t:(9*down(t),0,0)}, {'Hips':lambda t:[0,-.039*down(t),-.015*down(t)]},False)
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('source',type=Path);parser.add_argument('--out',type=Path,default=ROOT/'assets/glb');parser.add_argument('--cache',type=Path);parser.add_argument('--report',type=Path,default=ROOT/'tools/CH7-registre-optimisation.json');args=parser.parse_args()
 args.out.mkdir(exist_ok=True,parents=True);registry=[]
 with tempfile.TemporaryDirectory() as tmp:
  lib=getlib(Path(tmp))
  for prefix,target,spec,speed in ASSETS:
   src,=args.source.glob(prefix+'*.glb')
   out=args.out/('CH7-'+target+'-Anime.glb');o=Rebuild(src,lib,args.cache/(src.stem+'.png') if args.cache else None)
   if prefix=='objets':o.lever()
   elif prefix=='celui':conductor(o)
   elif prefix=='boss':boss(o)
   else:animals(o,prefix,spec,speed)
   temp=out.with_suffix('.tmp');o.write(temp);temp.replace(out)
   r=dict(source=src.name,name=out.name,before=src.stat().st_size,after=out.stat().st_size,source_sha256=digest(src.read_bytes()),sha256=digest(out.read_bytes()),original_animations=o.existing,animations=len(o.j['animations']),new_animations=[a['name'] for a in o.j['animations'][o.existing:]],bones=len(o.j['skins'][0]['joints']),triangles=o.old['accessors'][o.old['meshes'][0]['primitives'][0]['indices']]['count']//3,texture_bytes_before=o.texture_before,texture_bytes_after=o.texture_after,texture_rgba_sha256=o.pixel_hash,texture_format=('WebP lossless exact RGBA 4096x2048' if o.webp else 'PNG sRGB RGBA 4096x2048'),lossless_meshopt=True,lossless_texture_pixels=True)
   registry.append(r);print(out.name,r['before'],r['after'],len(r['new_animations']), 'OK',flush=True)
 args.report.write_text(json.dumps(registry,ensure_ascii=False,indent=2)+'\n')
if __name__=='__main__':main()
