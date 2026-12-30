"""Original, deterministic mobile scenery, Blender 4.x. Coordinates X/Y ground, Z up."""
import bpy, math, random, json, os, hashlib
from mathutils import Vector
from math import sin,cos,pi
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'assets/glb'
out.mkdir(parents=True,exist_ok=True)
rng=random.Random(606)
COLORS={
 'marbre_ivoire':(.86,.82,.72,0,.47),'marbre_clair':(.96,.92,.82,0,.38),
 'marbre_ombre':(.59,.58,.55,0,.65),'marbre_veine':(.73,.73,.68,0,.48),
 'or_patine':(.65,.39,.095,.72,.28),'or_lumiere':(.94,.68,.22,.71,.24),
 'bronze':(.27,.16,.075,.65,.36),'tuile_bleue':(.12,.22,.32,.28,.59),
 'pierre_bleue':(.37,.45,.56,0,.8),'pierre_grise':(.28,.34,.39,0,.9),
 'pierre_lumineuse':(.52,.59,.65,0,.83),'neige':(.89,.93,.97,0,.85),
 'herbe':(.23,.39,.19,0,.85),'herbe_claire':(.39,.47,.23,0,.89),
 'bois':(.23,.145,.09,0,.86),'olivier':(.27,.37,.22,0,.87),'olivier_clair':(.41,.51,.31,0,.85),
 'lapis':(.028,.35,.64,.28,.22),'cristal':(.18,.69,.95,.18,.22),'fleur':(.67,.46,.74,0,.65)}
mesh={}
def add(mat,v,f):
    vv,ff=mesh.setdefault(mat,([],[])); i=len(vv); vv.extend(v); ff.extend([[i+j for j in face] for face in f])
def box(x,y,z,a,b,c,mat):
    v=[(x+sx*a/2,y+sy*b/2,z+sz*c/2) for sx,sy,sz in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    add(mat,v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def rings(x,y,levels,n,mat,flutes=0,phase=0):
    v=[]
    for z,rx,ry in levels:
        for i in range(n):
            t=2*pi*i/n+phase
            f=1-.065*(.5+.5*cos(t*flutes)) if flutes else 1
            v.append((x+rx*cos(t)*f,y+ry*sin(t)*f,z))
    f=[tuple(range(n-1,-1,-1))]
    for j in range(len(levels)-1):
        for i in range(n): f.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    f.append(tuple(range((len(levels)-1)*n,len(levels)*n)))
    add(mat,v,f)
def ell(x,y,z,rx,ry,rz,mat,n=18,m=10):
    v=[(x,y,z-rz)]
    for j in range(1,m):
        t=-pi/2+pi*j/m
        for i in range(n):
            a=2*pi*i/n; v.append((x+rx*cos(t)*cos(a),y+ry*cos(t)*sin(a),z+rz*sin(t)))
    v.append((x,y,z+rz)); k=len(v)-1
    f=[(0,1+(i+1)%n,1+i) for i in range(n)]
    for j in range(m-2):
        for i in range(n): f.append((1+j*n+i,1+j*n+(i+1)%n,1+(j+1)*n+(i+1)%n,1+(j+1)*n+i))
    for i in range(n): f.append((k,1+(m-2)*n+i,1+(m-2)*n+(i+1)%n))
    add(mat,v,f)
def beam(a,b,r1,r2,mat,n=10):
    a=Vector(a);b=Vector(b);d=(b-a).normalized(); u=d.cross(Vector((0,0,1)))
    if u.length<.01:u=d.cross(Vector((0,1,0)))
    u.normalize(); v=d.cross(u)
    arr=[tuple(p+u*(r*cos(2*pi*i/n))+v*(r*sin(2*pi*i/n))) for p,r in [(a,r1),(b,r2)] for i in range(n)]
    add(mat,arr,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])
def plate(poly,y,depth,mat):
    n=len(poly); v=[(x,y+dy,z) for dy in [-depth/2,depth/2] for x,z in poly]
    add(mat,v,[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)])
def column(x,y,h):
    box(x,y,.23,1.58,1.58,.22,'marbre_ombre');box(x,y,.38,1.45,1.45,.14,'marbre_clair')
    rings(x,y,[(.45,.72,.72),(.55,.79,.79),(.68,.68,.68),(.78,.61,.61)],40,'marbre_clair')
    rings(x,y,[(.78,.57,.57),(h*.40,.56,.56),(h*.76,.51,.51),(h+.35,.49,.49)],64,'marbre_ivoire',16)
    for z,r in [(h+.3,.56),(h+.43,.62),(h+.60,.71)]:
        rings(x,y,[(z,r,r),(z+.10,r,r)],32,'or_patine')
    box(x,y,h+.84,1.53,1.53,.24,'marbre_clair')
    for s in [-1,1]:
        ell(x+s*.53,y-.68,h+.62,.25,.13,.25,'or_lumiere',16,8)
        ell(x+s*.53,y+.68,h+.62,.25,.13,.25,'or_lumiere',16,8)
def temple(palace):
    w,d,h=(25,12,10) if palace else (16,11,7)
    for j in range(4):
        box(0,-.8+j*.42,-.22+j*.13,w+4-j*.85,d+5-j*.76,.25,'marbre_ombre' if j==0 else 'marbre_clair')
    # Long front stairway and tiled floor, without a solid central door.
    for j in range(4):
        box(0,-d*.50-2.1+j*.50,-.22+j*.13,w*.65,2.1-j*.34,.25,'marbre_ivoire')
    for x in [-1,1]:
        for y in [-1,1]:
            for i in range(3 if palace else 2): column(x*(w*.42-i*2.7),y*d*.42,h)
        for k in range(5): box(x*w*.45,-d*.25+k*d*.12,h*.52,.58,d*.12-.05,h,'marbre_veine')
    box(0,0,h+1.12,w+1,d+1,.55,'marbre_ivoire')
    box(0,0,h+1.47,w+1.5,d+1.4,.15,'or_patine')
    box(0,0,h+1.73,w+1.8,d+1.7,.28,'marbre_clair')
    for j in range(int(w/1.1)):
        x=-w*.5+.6+j*1.1
        for y in [-d*.52,d*.52]:
            box(x,y,h+1.14,.20,.16,.33,'or_patine')
    base=h+1.83; peak=base+3.2
    for side in (-1,1):
        y=side*(d*.5+.28)
        plate([(-w*.54,base),(w*.54,base),(0,peak)],y,.38,'marbre_ivoire')
        beam((-w*.58,y,base),(0,y,peak+.16),.15,.15,'or_lumiere',8)
        beam((0,y,peak+.16),(w*.58,y,base),.15,.15,'or_lumiere',8)
        for k in range(5):
            x=(k-2)*w*.15; z=base+.35+(.9-abs(k-2)*.22)
            ell(x,y+side*.24,z,.46,.15,.46,'lapis' if k==2 else 'or_patine',18,10)
            for s in [-1,1]:
                beam((x+s*.2,y+side*.27,z-.1),(x+s*.51,y+side*.29,z+.35),.09,.025,'or_lumiere',6)
    # Tile roof: tiled ridges, gold eaves and ridge crown.
    for sign in [-1,1]:
        v=[(0,-d*.5-.8,peak),(sign*(w*.57),-d*.5-.8,base),(sign*(w*.57),d*.5+.8,base),(0,d*.5+.8,peak)]
        add('tuile_bleue',v,[(0,1,2,3) if sign>0 else (3,2,1,0)])
        for k in range(int(d/.49)+4):
            y=-d*.5-.8+k*.49
            beam((0,y,peak+.07),(sign*w*.57,y,base+.07),.073,.073,'or_patine' if k%4==0 else 'tuile_bleue',8)
    beam((0,-d*.5-1,peak+.12),(0,d*.5+1,peak+.12),.20,.20,'or_lumiere',12)
    if palace:
        # Divine crest and flanking obelisks
        for s in [-1,1]:
            x=s*(w*.51+1);y=-d*.50-1.6
            box(x,y,.35,1.6,1.6,.7,'marbre_ombre')
            rings(x,y,[(.7,.61,.61),(5.4,.33,.33),(6.1,0,0)],4,'marbre_clair',phase=pi/4)
            rings(x,y,[(5.25,.40,.40),(5.49,.37,.37)],4,'or_lumiere',phase=pi/4)
        plate([(-.35,peak+.4),(.45,peak+1.65),(.12,peak+1.65),(.8,peak+2.55),(-.42,peak+1.5),(-.05,peak+1.5)],-d*.50-.4,.2,'or_lumiere')
def statue():
    box(0,0,.14,3.0,3,.28,'marbre_ombre');box(0,0,.48,2.62,2.62,.45,'marbre_clair');box(0,0,.79,2.95,2.95,.18,'marbre_ivoire')
    # Draped robe: carved folds, anatomy and recognizable face.
    rings(0,0,[(.88,.96,.59),(1.2,.89,.53),(2.0,.76,.49),(2.65,.53,.42),(3.10,.66,.45),(3.44,.78,.45),(3.63,.67,.40)],64,'marbre_ivoire',12)
    for i in range(12):
        a=2*pi*i/12
        beam((.93*cos(a),.58*sin(a),.92),(.54*cos(a+.12),.42*sin(a+.12),2.88),.035,.02,'marbre_veine',8)
    for s in [-1,1]:
        ell(s*.33,-.14,.99,.33,.52,.16,'marbre_clair')
        ell(s*.67,0,3.38,.29,.31,.33,'marbre_ivoire')
    ell(0,0,3.76,.25,.24,.31,'marbre_clair')
    ell(0,-.02,4.23,.43,.36,.53,'marbre_clair',32,16)
    ell(0,-.35,4.27,.095,.12,.17,'marbre_clair')
    for s in [-1,1]:
        ell(s*.20,-.319,4.37,.13,.06,.044,'marbre_ombre',12,6)
        ell(s*.405,0,4.23,.075,.09,.13,'marbre_ivoire')
        for k in range(7):
            a=-.2+k*.38; ell(s*.34*cos(a),.12+.25*sin(a),4.63-.11*k,.16,.17,.145,'marbre_veine',12,8)
        for k in range(4):
            ell(s*(.055+k*.068),-.32,3.98+.045*k,.093,.13,.16,'marbre_veine',12,8)
    ell(0,.02,4.65,.42,.35,.15,'marbre_veine')
    for i in range(12):
        a=i*pi/11;ell(.44*cos(a),.34*sin(a)-.04,4.59,.10,.055,.058,'or_patine',10,6)
    beam((-.68,0,3.43),(-.88,-.02,2.86),.24,.19,'marbre_ivoire',18)
    beam((-.88,-.02,2.86),(-.54,-.48,2.68),.18,.13,'marbre_clair',18);ell(-.50,-.53,2.68,.17,.12,.12,'marbre_clair')
    beam((.70,0,3.43),(1.0,-.05,3.02),.23,.18,'marbre_ivoire',18)
    beam((1,-.05,3.02),(1.20,-.37,3.67),.18,.12,'marbre_clair',18);ell(1.20,-.38,3.69,.15,.16,.17,'marbre_clair')
    beam((1.22,-.40,1.0),(1.22,-.4,5.56),.065,.065,'or_patine',12)
    plate([(1.05,5.28),(1.42,6.52),(.97,6.05),(1.08,6.68),(.52,5.56),(.98,5.85)],-.40,.16,'or_lumiere')
    # Engraved pedestal shield
    ell(0,-1.34,.49,.43,.09,.27,'or_patine',20,8)
    plate([(-.17,.37),(.03,.63),(-.03,.51),(.16,.71),(0,.43),(.05,.52)],-1.44,.04,'or_lumiere')
def tree(x,y,z,s):
    beam((x,y,z),(x+.3*s,y,z+1.7*s),.16*s,.10*s,'bois',10)
    for i in range(5):
        a=i*2*pi/5; xx=x+.75*s*cos(a);yy=y+.75*s*sin(a);zz=z+(1.8+.15*(i%3))*s
        beam((x+.2*s,y,z+1.0*s),(xx,yy,zz),.11*s,.055*s,'bois',8)
        ell(xx,yy,zz,.95*s,.72*s,.57*s,'olivier' if i%2 else 'olivier_clair',12,8)
def island():
    n=48; v=[]
    for j,(z,r) in enumerate([(5.0,13.3),(4.5,14),(.7,12),(-3.6,9.3),(-7.0,7.0),(-11.2,3.5),(-14.6,.5)]):
        for i in range(n):
            a=2*pi*i/n; m=1+.1*sin(a*5+j*.7)+.09*cos(a*9-j)
            v.append((r*m*cos(a),r*m*sin(a),z+.53*sin(a*7+j*.85)))
    for j in range(6):
        for i in range(n):
            ids=[j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i]
            add(['pierre_grise','pierre_bleue','pierre_lumineuse'][(i*7+j)%3],[v[k] for k in ids],[(3,2,1,0)])
    for i in range(n):add('herbe' if i%3 else 'herbe_claire',[(0,0,5.08),v[i],v[(i+1)%n]],[(0,1,2)])
    for i in range(7):
        a=2*pi*i/7;tree(8*cos(a),8*sin(a),5.04,.8+(.2*(i%3)))
    for i in range(26):
        a=rng.uniform(0,2*pi);r=rng.uniform(2,11);ell(r*cos(a),r*sin(a),5.15,.17,.23,.16,'fleur',8,5)
    # Faceted lapis deposits at rock strata.
    for i in range(5):
        a=i*1.26;r=10.4; x=r*cos(a);y=r*sin(a)
        rings(x,y,[(.25,.64,.64),(1.8,.65,.65),(3.1,.03,.03)],6,'cristal',phase=a)
def mountains():
    for k,(x,y,r,h) in enumerate([(-18,1,15,37),(1,-3,19,53),(22,0,16,42),(-34,4,12,24),(36,-7,14,30)]):
        n=36; v=[]
        for j,(z,f) in enumerate([(0,1),(h*.18,.83),(h*.42,.63),(h*.66,.45),(h*.83,.23),(h*.96,.10),(h,.01)]):
            for i in range(n):
                a=2*pi*i/n; m=1+.18*sin(5*a+k)+.14*sin(9*a+j)
                v.append((x+r*f*m*cos(a)+j*.34,y+r*.73*f*m*sin(a),z+(1-f)*1.6*sin(a*3+k)))
        for j in range(6):
            for i in range(n):
                ids=[j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i]
                add('neige' if j>=4 and (i+j)%5 else ('pierre_bleue' if i%3 else 'pierre_lumineuse'),[v[z] for z in ids],[(0,1,2,3)])
def export(name,fun,desc):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    mesh.clear();fun()
    tri=0
    for key,(v,f) in mesh.items():
        data=bpy.data.meshes.new(key);data.from_pydata(v,[],f);data.update()
        obj=bpy.data.objects.new(key,data);bpy.context.collection.objects.link(obj)
        ma=bpy.data.materials.get(key) or bpy.data.materials.new(key);ma.use_nodes=True
        r,g,b,met,rough=COLORS[key];ma.diffuse_color=(r,g,b,1)
        p=ma.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(r,g,b,1);p.inputs['Metallic'].default_value=met;p.inputs['Roughness'].default_value=rough
        if key=='cristal':p.inputs['Emission Color'].default_value=(.06,.22,.45,1);p.inputs['Emission Strength'].default_value=.45
        data.materials.append(ma)
        tri+=sum(len(a)-2 for a in f)
    path=out/name
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,export_yup=True,export_animations=False)
    return dict(name=name,description=desc,bytes=path.stat().st_size,triangles=tri,materials=len(mesh),sha256=hashlib.sha256(path.read_bytes()).hexdigest())
reg=[
 export('CH6-Decor-Temple-Olympe.glb',lambda:temple(False),'Temple dorique : colonnes cannelées, frontons, frise, gradins de marbre et couverture bleu-or.'),
 export('CH6-Decor-Palais-Divin.glb',lambda:temple(True),'Palais monumental à portail central ouvert, douze colonnes, obélisques et emblème de foudre.'),
 export('CH6-Decor-Statue-Divine.glb',statue,'Statue originale en marbre, drapé sculpté, couronne, visage, sceptre et éclair doré.'),
 export('CH6-Decor-Ile-Flottante.glb',island,'Île rocheuse suspendue, couches irrégulières, oliviers, fleurs et cristaux de lapis.'),
 export('CH6-Decor-Massif-Olympe.glb',mountains,'Massif montagneux à cinq pics de roche bleue et sommets enneigés.')]
(out.parents[1]/'tools'/'CH6-decor-registre.json').write_text(json.dumps(reg,ensure_ascii=False,indent=2))
