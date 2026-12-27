"""Original low-poly human guardians. Hierarchical rigid-part GLB animations."""
import math,json,struct
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
# Tiny dependency-light triangle mesh helper for this generator.
class Mesh:
    def __init__(self,v,f,process=False):
        self.vertices=np.asarray(v,dtype=float);self.faces=np.asarray(f,dtype=int)
    def copy(self):return Mesh(self.vertices.copy(),self.faces.copy())
    def apply_transform(self,m):self.vertices=self.vertices@m[:3,:3].T+m[:3,3]
    def apply_translation(self,t):self.vertices+=np.asarray(t)
    def fix_normals(self):
        a,b,c=self.vertices[self.faces[:,0]],self.vertices[self.faces[:,1]],self.vertices[self.faces[:,2]]
        if np.sum(np.einsum("ij,ij->i",a,np.cross(b,c)))<0:self.faces=self.faces[:,[0,2,1]]
    @property
    def vertex_normals(self):
        a,b,c=self.vertices[self.faces[:,0]],self.vertices[self.faces[:,1]],self.vertices[self.faces[:,2]]
        n=np.cross(b-a,c-a);v=np.zeros_like(self.vertices)
        for i in range(3):np.add.at(v,self.faces[:,i],n)
        return v/np.maximum(np.linalg.norm(v,axis=1)[:,None],1e-10)
def sphere_mesh(detail):
    seg=12 if detail==1 else 18; rings=7 if detail==1 else 12
    v=[[0,1,0]]
    for j in range(1,rings):
        th=math.pi*j/rings
        for i in range(seg):
            a=2*math.pi*i/seg;v.append([math.sin(th)*math.cos(a),math.cos(th),math.sin(th)*math.sin(a)])
    v.append([0,-1,0]);f=[]
    for i in range(seg):
        k=(i+1)%seg;f.append([0,1+i,1+k])
        for r in range(rings-2):
            a=1+r*seg+i;b=1+r*seg+k;f.extend([[a,a+seg,b],[b,a+seg,b+seg]])
        a=1+(rings-2)*seg+i;b=1+(rings-2)*seg+k;f.append([a,len(v)-1,b])
    m=Mesh(v,f);m.fix_normals();return m
def box_mesh(extents):
    x,y,z=np.array(extents)/2;v=[[-x,-y,-z],[x,-y,-z],[x,y,-z],[-x,y,-z],[-x,-y,z],[x,-y,z],[x,y,z],[-x,y,z]]
    f=[[0,2,1],[0,3,2],[4,5,6],[4,6,7],[0,1,5],[0,5,4],[3,7,6],[3,6,2],[0,4,7],[0,7,3],[1,2,6],[1,6,5]]
    return Mesh(v,f)
def euler_matrix(*angles):
    m=np.eye(4);m[:3,:3]=Rotation.from_euler("xyz",angles).as_matrix();return m
def align(a,b):
    b=np.asarray(b);a=np.asarray(a);cross=np.cross(a,b);n=np.linalg.norm(cross);dot=np.dot(a,b)
    m=np.eye(4)
    if n<1e-8:
        if dot<0:m[:3,:3]=Rotation.from_rotvec([math.pi,0,0]).as_matrix()
    else:m[:3,:3]=Rotation.from_rotvec(cross/n*math.atan2(n,dot)).as_matrix()
    return m
def concat(items):
    vs=[];fs=[];offset=0
    for m in items:vs.append(m.vertices);fs.append(m.faces+offset);offset+=len(m.vertices)
    return Mesh(np.concatenate(vs),np.concatenate(fs))
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"guards";OUT.mkdir(parents=True,exist_ok=True)
def build(name,accent,skin,metal):
    doc={"asset":{"version":"2.0","generator":"Sync30 original human guardians"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"materials":[],"buffers":[],"bufferViews":[],"accessors":[],"animations":[]}
    buf=bytearray(); groups={}
    def acc(data,kind,ctype,target=None,bounds=False):
        data=np.ascontiguousarray(data);buf.extend(b'\0'*((-len(buf))%4));off=len(buf);buf.extend(data.tobytes())
        v={"buffer":0,"byteOffset":off,"byteLength":data.nbytes}
        if target:v["target"]=target
        vi=len(doc["bufferViews"]);doc["bufferViews"].append(v)
        a={"bufferView":vi,"componentType":ctype,"count":len(data),"type":kind}
        if bounds:
            a["min"]=np.atleast_1d(data.min(0)).astype(float).tolist();a["max"]=np.atleast_1d(data.max(0)).astype(float).tolist()
        i=len(doc["accessors"]);doc["accessors"].append(a);return i
    def mat(ncol,c,rough=.65,met=0,emit=None):
        d={"name":ncol,"pbrMetallicRoughness":{"baseColorFactor":[*c,1],"roughnessFactor":rough,"metallicFactor":met}}
        if emit:d["emissiveFactor"]=emit
        i=len(doc["materials"]);doc["materials"].append(d);return i
    cloth=mat("Tunique",accent); plates=mat("Acier",metal,.42,.55); dark=mat("Cuir sombre",(.075,.049,.043)); trim=mat("Laiton",(.72,.40,.1),.42,.52)
    face=mat("Peau",skin,.64); hair=mat("Cheveux",(.05,.024,.016),.78); white=mat("Blanc des yeux",(.91,.89,.83),.35); pupil=mat("Yeux",(.06,.13,.16),.32); lips=mat("Bouche",(.28,.11,.08)); blade=mat("Lame",(.72,.78,.85),.27,.78); light=mat("Sceau",(.92,.14,.08),.46,.0,[.35,.025,.01])
    def node(n,loc=(0,0,0),parent=None):
        i=len(doc["nodes"]);doc["nodes"].append({"name":n,"translation":list(loc)})
        if parent is not None:doc["nodes"][parent].setdefault("children",[]).append(i)
        return i
    def add(j,m,mesh,loc=(0,0,0),scale=(1,1,1),rotation=(0,0,0)):
        mesh=mesh.copy();mesh.vertices*=np.array(scale);mesh.apply_transform(euler_matrix(*rotation));mesh.apply_translation(loc)
        groups.setdefault((j,m),[]).append(mesh)
    def ell(j,m,p,s,detail=2,rot=(0,0,0)):
        add(j,m,sphere_mesh(detail),p,s,rot)
    def box(j,m,p,s,rot=(0,0,0)):
        add(j,m,box_mesh(s),p,rotation=rot)
    def cyl(j,m,a,b,r1,r2,sides=10):
        a,b=np.array(a),np.array(b);d=b-a;length=np.linalg.norm(d)
        # use y-up radial sections; transform local longitudinal Y to vector.
        pts=[];faces=[]
        for y,r in [(-length/2,r1),(length/2,r2)]:
            for i in range(sides):
                t=2*math.pi*i/sides;pts.append([r*math.cos(t),y,r*math.sin(t)])
        for i in range(sides):
            k=(i+1)%sides;faces.extend([(i,sides+i,k),(k,sides+i,sides+k)])
        for i in range(1,sides-1):faces.extend([(0,i,i+1),(sides,sides+i+1,sides+i)])
        mesh=Mesh(pts,faces,process=False);mesh.fix_normals()
        mesh.apply_transform(align([0,1,0],d/length));add(j,m,mesh,(a+b)/2)
    def prism(j,m,points,depth,z):
        n=len(points);v=[(x,y,z-depth/2) for x,y in points]+[(x,y,z+depth/2) for x,y in points];f=[]
        for i in range(1,n-1):f.extend([(0,i+1,i),(n,n+i,n+i+1)])
        for i in range(n):
            k=(i+1)%n;f.extend([(i,k,n+i),(k,n+k,n+i)])
        mesh=Mesh(v,f,process=False);mesh.fix_normals();add(j,m,mesh)
    root=node("Humain_Gardien");hip=node("Bassin",(0,.90,0),root);torso=node("Torse",(0,.11,0),hip);head=node("Tete",(0,.56,0),torso)
    ell(hip,dark,(0,.02,0),(.20,.15,.15));ell(torso,cloth,(0,.22,0),(.25,.33,.15))
    # Angular layered cuirass and central crest, visible from camera front (-Z).
    ell(torso,plates,(0,.30,-.045),(.265,.25,.16),1)
    prism(torso,trim,[(-.20,.38),(-.13,.14),(0,.08),(.13,.14),(.20,.38),(0,.45)],.022,-.19)
    prism(torso,plates,[(-.17,.37),(-.1,.16),(0,.12),(.1,.16),(.17,.37),(0,.41)],.027,-.205)
    prism(torso,light,[(0,.34),(.047,.27),(0,.20),(-.047,.27)],.02,-.226)
    box(hip,dark,(0,.07,0),(.39,.075,.29));box(hip,trim,(0,.07,-.16),(.098,.075,.034))
    # Split coat tails and back panel.
    for sign in (-1,1):
        prism(hip,cloth,[(sign*.019,.035),(sign*.205,.035),(sign*.22,-.28),(sign*.07,-.23)],.055,-.12)
        prism(hip,plates,[(sign*.17,.025),(sign*.26,-.04),(sign*.22,-.18),(sign*.12,-.14)],.054,-.02)
    ell(torso,cloth,(0,.07,.155),(.18,.30,.055),1)
    cyl(torso,face,(0,.45,0),(0,.61,0),.067,.073)
    # Human face, ears, visible eyes, nose, jaw and open-face helm.
    ell(head,face,(0,.115,0),(.112,.155,.095))
    ell(head,face,(0,.057,-.028),(.085,.075,.073))
    for sign in (-1,1):
        ell(head,face,(sign*.107,.11,.009),(.022,.038,.024),1)
        ell(head,white,(sign*.042,.135,-.084),(.028,.014,.014))
        ell(head,pupil,(sign*.042,.135,-.095),(.012,.012,.007))
        box(head,hair,(sign*.040,.155,-.088),(.047,.011,.014),(0,0,sign*.08))
        # Open cheek guards and ear protection.
        ell(head,plates,(sign*.094,.14,.025),(.045,.127,.069),1)
    ell(head,face,(0,.111,-.098),(.019,.032,.024),1)
    ell(head,lips,(0,.073,-.082),(.029,.006,.010),1)
    ell(head,hair,(0,.222,.025),(.112,.064,.089),1)
    ell(head,plates,(0,.228,.015),(.135,.07,.111),1)
    box(head,trim,(0,.205,-.085),(.205,.024,.035))
    prism(head,trim,[(0,.296),(.035,.252),(0,.215),(-.035,.252)],.017,-.09)
    arms=[];hands=[];legs=[];shins=[]
    for sign in (-1,1):
        u=node("Bras_"+str(sign),(sign*.265,.39,0),torso);f=node("AvantBras_"+str(sign),(0,-.235,0),u);h=node("Main_"+str(sign),(0,-.207,0),f)
        arms.append(u);hands.append(f)
        ell(u,plates,(sign*.018,-.015,0),(.115,.118,.123),1)
        ell(u,trim,(sign*.03,-.076,0),(.095,.026,.097),1)
        cyl(u,cloth,(0,-.05,0),(0,-.235,0),.07,.062)
        ell(f,plates,(0,-.075,0),(.068,.105,.07),1)
        cyl(f,dark,(0,-.06,0),(0,-.191,0),.057,.05)
        ell(h,face,(0,-.039,0),(.053,.073,.047))
        if sign>0:
            # One-handed sword, downward at rest, glows at grip.
            box(h,dark,(0,-.037,-.048),(.036,.16,.036),(math.pi/2,0,0))
            box(h,trim,(0,-.037,-.135),(.16,.035,.038))
            # Sword aligned along forward Z, via a separate node not the wrist.
            # Visible blade in a raised vertical stance.
            box(h,blade,(0,-.037,-.34),(.065,.026,.39))
            ell(h,blade,(0,-.037,-.56),(.033,.016,.055),1)
        else:
            shield=node("Bouclier",(-.018,-.04,-.075),f)
            points=[(-.145,.17),(0,.215),(.145,.17),(.14,-.045),(0,-.22),(-.14,-.045)]
            prism(shield,trim,points,.064,-.12)
            pts=[(x*.84,y*.84) for x,y in points];prism(shield,plates,pts,.067,-.14)
            prism(shield,cloth,[(0,.14),(.075,.04),(0,-.12),(-.075,.04)],.025,-.18)
            ell(shield,trim,(0,0,-.20),(.035,.035,.02),1)
        leg=node("Cuisse_"+str(sign),(sign*.112,-.05,0),hip);shin=node("Tibia_"+str(sign),(0,-.37,0),leg)
        legs.append(leg);shins.append(shin)
        cyl(leg,dark,(0,0,0),(0,-.37,0),.09,.072)
        ell(leg,plates,(0,-.18,-.034),(.086,.18,.065),1)
        ell(shin,trim,(0,-.02,-.04),(.082,.069,.069),1)
        cyl(shin,plates,(0,-.06,0),(0,-.35,0),.071,.057)
        ell(shin,dark,(0,-.38,-.046),(.080,.088,.145),1)
        box(shin,dark,(0,-.431,-.035),(.149,.042,.25))
    for (j,m),items in groups.items():
        mesh=concat(items)
        verts=np.asarray(mesh.vertices,dtype='<f4');norms=np.asarray(mesh.vertex_normals,dtype='<f4');idx=np.asarray(mesh.faces.flatten(),dtype='<u4')
        primitive={"attributes":{"POSITION":acc(verts,"VEC3",5126,34962,True),"NORMAL":acc(norms,"VEC3",5126,34962)},"indices":acc(idx,"SCALAR",5125,34963),"material":m}
        if "mesh" not in doc["nodes"][j]:
            doc["nodes"][j]["mesh"]=len(doc["meshes"]);doc["meshes"].append({"primitives":[]})
        doc["meshes"][doc["nodes"][j]["mesh"]]["primitives"].append(primitive)
    def animation(n,duration,poses):
        t=np.linspace(0,duration,25,dtype='<f4');a={"name":n,"samplers":[],"channels":[]}
        ti=acc(t,"SCALAR",5126,bounds=True)
        for j,fn in poses.items():
            angles=np.array([fn(x/duration) for x in t]);q=Rotation.from_euler('xyz',angles).as_quat().astype('<f4')
            # Adjacent signs must be continuous for linear quaternion interpolation.
            for k in range(1,len(q)):
                if np.dot(q[k],q[k-1])<0:q[k]*=-1
            oi=acc(q,"VEC4",5126)
            a["channels"].append({"sampler":len(a["samplers"]),"target":{"node":j,"path":"rotation"}});a["samplers"].append({"input":ti,"output":oi,"interpolation":"LINEAR"})
        doc["animations"].append(a)
    for n,dur,amp in [("idle",2.4,.035),("walk",1.02,.52),("run",.68,.78)]:
        poses={torso:lambda u,a=amp:(.04+a*.10*math.sin(4*math.pi*u),0,.05*a*math.sin(2*math.pi*u)),head:lambda u:(.02,.07*math.sin(2*math.pi*u),0)}
        for i,sign in enumerate([-1,1]):
            poses[arms[i]]=lambda u,s=sign,a=amp:(-s*a*.68*math.sin(2*math.pi*u),0,s*.14)
            poses[hands[i]]=lambda u,s=sign,a=amp:(-.12-a*.21*max(0,s*math.sin(2*math.pi*u)),0,0)
            poses[legs[i]]=lambda u,s=sign,a=amp:(s*a*math.sin(2*math.pi*u),0,0)
            poses[shins[i]]=lambda u,s=sign,a=amp:(max(0,-s*a*.8*math.sin(2*math.pi*u)),0,0)
        animation(n,dur,poses)
    animation("roar",.70,{torso:lambda u:(-.12*math.sin(math.pi*u),-.2*math.sin(math.pi*u),0),arms[1]:lambda u:(-1.0*math.sin(math.pi*u),.3, .2),arms[0]:lambda u:(-.25*math.sin(math.pi*u),0,-.15),hands[1]:lambda u:(-.45,0,0)})
    animation("attack_melee",.58,{torso:lambda u:(.2*math.sin(math.pi*u),.75*math.sin(2*math.pi*u),0),arms[1]:lambda u:(-1.15*math.sin(math.pi*u),.9*math.sin(2*math.pi*u),.3+.65*math.sin(math.pi*u)),hands[1]:lambda u:(-.4*math.sin(math.pi*u),0,0),arms[0]:lambda u:(-.55*math.sin(math.pi*u),0,-.2)})
    animation("hit",.34,{torso:lambda u:(-.32*math.sin(math.pi*u),0,.1*math.sin(math.pi*u)),head:lambda u:(-.15*math.sin(math.pi*u),0,0)})
    buf.extend(b'\0'*((-len(buf))%4));doc["buffers"]=[{"byteLength":len(buf)}]
    js=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
    path=OUT/(name+".glb");path.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(js)+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\0")+buf)
    print(path.name,"bytes",path.stat().st_size,"triangles",sum(len(m.faces) for items in groups.values() for m in items),"clips",len(doc["animations"]))
for v in [("gardien-forestier",(.23,.34,.15),(.55,.30,.19),(.20,.29,.26)),("garde-riviere",(.10,.27,.39),(.72,.47,.30),(.26,.35,.43)),("garde-capitaine",(.42,.10,.12),(.42,.23,.15),(.23,.24,.29))]:
    build(*v)
