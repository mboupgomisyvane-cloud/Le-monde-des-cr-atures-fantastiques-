"""Original detailed farm environment, Godot coordinates: local origin world (0,0,-80).
All geometry is modeled, with separate animated rotor and material batches."""
import bpy, math, random, os
from mathutils import Vector
from math import sin,cos,pi
random.seed(210)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def rgba(hex):
    h=hex.lstrip('#');return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
palette={'red':'#b72118','red2':'#d82d20','red3':'#f13b26','red4':'#971b17','white':'#fff0d4','white2':'#d6c9af','slate':'#263748','slate2':'#314558','slate3':'#415464','slate4':'#202b39','glass':'#2676aa','glass2':'#174e77','wood':'#a75e25','wood2':'#c9893e','wood3':'#d9994d','wood4':'#75451e','steel':'#31383b','steel2':'#68767c','silo':'#bdb9ac','silo2':'#d6d3c7','silo3':'#9f9b90','gold':'#e9ad35','gold2':'#ffd05b','gold3':'#c98b23','gold4':'#f6bb40','grass':'#79a82c','grass2':'#548e26','grass3':'#9ac83b','grass4':'#386c22','leaf':'#66a52d','leaf2':'#8fc43d','leaf3':'#b0d244','leaf4':'#437c24','dirt':'#d8a65d','dirt2':'#c18c4a','stone':'#8c887f','stone2':'#b5a28e','flower':'#fff8df','center':'#f7bc2b','water':'#5fb9cb','water2':'#8cddd8','lamp':'#ffd732'}
mats={}
for k,h in palette.items():
    m=bpy.data.materials.new(k);m.diffuse_color=rgba(h);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=rgba(h);p.inputs['Roughness'].default_value=.79 if not k.startswith('steel') else .43
    if k=='lamp':p.inputs['Emission Color'].default_value=rgba('#ffdd6a');p.inputs['Emission Strength'].default_value=2.5
    mats[k]=m
# Store local Godot x, y(vertical), z; Blender maps (x,-z,y).
batches={}
group='Farm'
def add(k,vs,fs,smooth=False):
    key=(group,k);v,f,s=batches.setdefault(key,([],[],[]));o=len(v);v.extend((x,-z,y) for x,y,z in vs);f.extend(tuple(o+i for i in a) for a in fs);s.extend([smooth]*len(fs))
def box(k,p,s):
    x,y,z=p;a,b,c=[q/2 for q in s];vs=[(x+i*a,y+j*b,z+l*c) for i,j,l in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]];add(k,vs,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def box_beam(k,a,b,w,d=None):
    a=Vector(a);b=Vector(b);v=(b-a).normalized();r=v.cross(Vector((0,0,1)))
    if r.length<.05:r=v.cross(Vector((0,1,0)))
    r.normalize();u=v.cross(r).normalized();r*=w/2;u*=(d or w)/2
    vs=[tuple(p+i*r+j*u) for p in (a,b) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    add(k,vs,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def cyl(k,a,b,r1,r2=None,n=12):
    a=Vector(a);b=Vector(b);v=(b-a).normalized();r=v.cross(Vector((0,0,1)))
    if r.length<.05:r=v.cross(Vector((0,1,0)))
    r.normalize();u=v.cross(r).normalized();r2=r1 if r2 is None else r2
    vs=[tuple(p+(r*cos(2*pi*i/n)+u*sin(2*pi*i/n))*rad) for p,rad in [(a,r1),(b,r2)] for i in range(n)]
    add(k,vs,[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],True)
def ell(k,p,s,n=12,m=7):
    x,y,z=p;a,b,c=s;vs=[]
    for j in range(m+1):
        lat=pi*j/m
        for i in range(n):
            t=2*pi*i/n;vs.append((x+a*sin(lat)*cos(t),y+b*cos(lat),z+c*sin(lat)*sin(t)))
    add(k,vs,[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(m) for i in range(n)],True)
def quad(k,pts,thick=.05):
    # shell of rectangular surface
    a,b,c=map(Vector,pts[:3]);n=(b-a).cross(c-a).normalized()*thick
    v=[tuple(Vector(p)+n) for p in pts]+[tuple(p) for p in pts];add(k,v,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
def wooden_window(x,y,z,w=1.15,h=1.25,front=1,cross=False):
    box('glass',(x,y,z),(w,h,.09));box('glass2',(x,y-h*.13,z+front*.05),(w*.95,h*.72,.02))
    for xx in [x-w*.5,x+w*.5]:box('white',(xx,y,z+front*.11),(.14,h+.24,.17))
    for yy in [y-h*.5,y+h*.5]:box('white',(x,yy,z+front*.11),(w+.25,.14,.18))
    if cross:
        for i in [-1,1]:box_beam('white',(x-w*.5,y-i*h*.5,z+front*.14),(x+w*.5,y+i*h*.5,z+front*.14),.12,.10)
    else:
        box('white',(x,y,z+front*.12),(.10,h,.10));box('white',(x,y,z+front*.12),(w,.10,.10))
def barn(cx,cz,scale=1):
    # local nested transformed builder for all geometry
    global group
    prev=group;group='Barn' if scale==1 else f'Shed_{cx}'
    # build around origin then transform this group's accumulated coordinates
    w,d=10,7;z=d/2;h=3.85
    # vertical individual board faces and matching side walls
    def roofheight(x):
        a=abs(x)
        return 7.85-(a/2.95)*1.76 if a<=2.95 else 6.09-(a-2.95)*1.07
    for side in (-1,1):
        for i in range(34):
            x=-4.85+i*9.7/33;top=roofheight(x)-.06
            box(random.choice(['red','red2','red2','red3']), (x,top*.5,side*z),(.281,top,.18))
            box('red4',(x+.139,top*.5,side*(z+.096)),(.019,top,.022))
        for i in range(24):
            zz=-3.37+i*6.74/23
            box(random.choice(['red','red2','red2','red3']),(side*5,1.93,zz),(.16,3.86,.283))
            box('red4',(side*5.09,1.93,zz+.14),(.023,3.86,.019))
        box('white',(side*4.94,1.95,z+.14),(.24,3.9,.25))
        box('white',(side*4.94,1.95,-z-.14),(.24,3.9,.25))
        box('red3',(0,3.88,side*(z+.13)),(9.85,.23,.24))
    # side depth wall roof: four sloping plates with tiled rows
    for side in (-1,1):
        pts=[(0,7.90),(2.95*side,6.14),(5.27*side,3.83)]
        for idx in range(2):
            x0,y0=pts[idx];x1,y1=pts[idx+1]
            f=lambda t:(x0+(x1-x0)*t,y0+(y1-y0)*t)
            quad('slate4',[(x0,y0,-3.93),(x0,y0,3.93),(x1,y1,3.93),(x1,y1,-3.93)],.15)
            for row in range(6):
                a=(row+.035)/6;b=(row+.965)/6;xa,ya=f(a);xb,yb=f(b)
                for col in range(12):
                    za=-3.92+col*7.84/12;zb=za+7.84/12-.025
                    quad(random.choice(['slate','slate2','slate3','slate4']),[(xa,ya+.235,za),(xa,ya+.235,zb),(xb,yb+.235,zb),(xb,yb+.235,za)],.055)
            for front in (-1,1):
                box_beam('white',(x0,y0-.09,front*3.93),(x1,y1-.09,front*3.93),.24,.25)
                box_beam('slate4',(x0,y0+.11,front*3.99),(x1,y1+.11,front*3.99),.19,.25)
    box_beam('slate2',(0,7.96,-4.02),(0,7.96,4.02),.23,.20)
    # double doors with X bracing, planked trim, handles
    for side in [-1,1]:
        xx=side*.99
        box('red3',(xx,1.78,z+.17),(1.89,3.48,.13))
        for i in range(8):box(random.choice(['red','red2','red3']),(xx-.83+i*.236,1.78,z+.25),(.225,3.43,.052))
        for x in [xx-.92,xx+.92]:box('white',(x,1.78,z+.30),(.15,3.55,.14))
        for y in [.11,3.46]:box('white',(xx,y,z+.30),(1.99,.16,.13))
        for i in [-1,1]:box_beam('white',(xx-.83,1.78-i*1.6,z+.35),(xx+.83,1.78+i*1.6,z+.35),.17,.10)
        box('steel',(side*.17,1.75,z+.43),(.075,.48,.10))
    box('white',(0,3.66,z+.32),(4.20,.23,.22))
    for x in [-3.43,3.43]:
        wooden_window(x,2.1,z+.13,1.24,1.25);wooden_window(x,2.1,-z-.13,1.24,1.25,-1)
    wooden_window(0,5.63,z+.13,1.6,1.62,1,True);wooden_window(0,5.63,-z-.13,1.6,1.62,-1,True)
    # side windows
    for side in (-1,1):
        for zz in [-1.9,1.5]:
            x=side*5.11;box('glass',(x,2.12,zz),(.09,1.28,1.20))
            for z0 in [zz-.63,zz+.63]:box('white',(x+side*.07,2.12,z0),(.17,1.49,.14))
            for y in [1.46,2.78,2.12]:box('white',(x+side*.07,y,zz),(.17,.13,1.37))
            box('white',(x+side*.08,2.12,zz),(.12,1.28,.10))
    # lamp and arm
    cyl('steel',(0,4.04,z+.14),(0,4.04,z+.60),.055);cyl('steel',(0,4.04,z+.60),(0,3.93,z+.79),.055)
    ell('lamp',(0,3.73,z+.79),(.14,.20,.14));cyl('steel',(0,3.92,z+.79),(0,4.05,z+.79),.37,.13,16)
    for (g,k),(v,f,s) in batches.items():
        if g==group:
            for i,(x,by,y) in enumerate(v):v[i]=(cx+x*scale,-cz+by*scale,y*scale)
    group=prev
barn(0,-1);barn(-29,32,.78);barn(28,36,.69)

# concrete silo behind right barn, architectural panel ribs + red domed cap
sx,sz=6.9,-1.7;r=1.63
for ring in range(9):
    y=.42+ring*.82
    cyl(random.choice(['silo','silo2']),(sx,y-.40,sz),(sx,y+.40,sz),r,r,28)
    cyl('silo3',(sx,y+.40,sz),(sx,y+.434,sz),r+.005,r+.005,28)
    for j in range(14):
        angle=2*pi*j/14+(ring%2)*pi/14
        xx=sx+(r+.008)*cos(angle);zz=sz+(r+.008)*sin(angle)
        cyl('silo3',(xx,y-.39,zz),(xx,y+.38,zz),.017,.017,6)
for i in range(8):
    a=pi*.5*i/8;b=pi*.5*(i+1)/8
    cyl(['red2','red3','red2','red'][i%4],(sx,7.4+1.68*sin(a),sz),(sx,7.4+1.68*sin(b),sz),r*cos(a)+.045,r*cos(b)+.01,32)
cyl('red4',(sx,7.36,sz),(sx,7.54,sz),1.75,1.75,32)
for j in range(12):
    ang=2*pi*j/12
    for i in range(8):
        a=pi*.5*i/8;b=pi*.5*(i+1)/8
        cyl('red3',(sx+(r+.045)*cos(a)*cos(ang),7.4+1.68*sin(a),sz+(r+.045)*cos(a)*sin(ang)),(sx+(r+.045)*cos(b)*cos(ang),7.4+1.68*sin(b),sz+(r+.045)*cos(b)*sin(ang)),.022,.022,6)
for x in [sx-.4,sx+.4]:cyl('steel',(x,.25,sz+r+.12),(x,7.60,sz+r+.12),.065,.065,10)
for j in range(16):cyl('steel2',(sx-.4,.50+j*.45,sz+r+.12),(sx+.4,.50+j*.45,sz+r+.12),.047,.047,10)
# windmill lattice
wx,wz=-7.20,-1.65;levels=[(.10,1.18),(2.45,.89),(4.75,.57),(7.5,.30)]
for i in [-1,1]:
    for j in [-1,1]:
        box_beam('wood2',(wx+i*1.18,.1,wz+j*1.18),(wx+i*.30,7.5,wz+j*.30),.22,.25)
for k in range(3):
    y0,a=levels[k];y1,b=levels[k+1]
    for sign in (-1,1):
        box_beam('wood',(wx-a,y0,wz+sign*a),(wx+b,y1,wz+sign*b),.14,.16)
        box_beam('wood2',(wx+a,y0,wz+sign*a),(wx-b,y1,wz+sign*b),.14,.16)
        box_beam('wood',(wx+sign*a,y0,wz-a),(wx+sign*b,y1,wz+b),.14,.16)
        box_beam('wood2',(wx+sign*a,y0,wz+a),(wx+sign*b,y1,wz-b),.14,.16)
        box_beam('wood3',(wx-a,y0+.08,wz+sign*a),(wx+a,y0+.08,wz+sign*a),.23,.24)
        box_beam('wood3',(wx+sign*a,y0+.08,wz-a),(wx+sign*a,y0+.08,wz+a),.23,.24)
box('wood4',(wx,7.52,wz),(.85,.45,.85));cyl('steel',(wx,8.0,wz-.4),(wx,8.0,wz+1.),.13,.13,12)
# static tail vane behind the rotor
box_beam('wood',(wx,8,wz-.2),(wx-2.1,8,wz-.88),.17,.16)
quad('wood2',[(wx-2.0,7.38,wz-.88),(wx-3.0,7.28,wz-1.10),(wx-3.0,8.76,wz-1.10),(wx-2.0,8.60,wz-.88)],.13)
# rotor centered at origin, attached to empty later. Local x-y plane
group='Rotor'
for i in range(12):
    a=2*pi*i/12
    rot=lambda r,t,z:(r*cos(a)-t*sin(a),r*sin(a)+t*cos(a),z)
    cyl('wood4',rot(.18,0,0),rot(2.40,0,0),.049,.049,8)
    q=[rot(.55,-.17,.09),rot(2.52,-.37,.09),rot(2.52,.37,.09),rot(.55,.17,.09)]
    quad('wood3' if i%2 else 'wood2',q,.10)
    box_beam('wood2',rot(.63,0,.20),rot(2.47,0,.20),.034,.03)
cyl('wood4',(0,0,-.18),(0,0,.30),.39,.39,20);cyl('wood2',(0,0,.30),(0,0,.49),.29,.21,20)
group='Farm'

# cart & barrels, bales modeled with rounded straw fibers and binding straps
def bale(x,y,z,w=1.7,h=1.04,d=1.08):
    # ellipsoidal rounded core plus short overlapping straw stalks on six faces
    box('gold',(x,y+h*.5,z),(w*.93,h*.93,d*.93))
    ell('gold4',(x,y+h*.5,z),(w*.52,h*.55,d*.54),16,9)
    for i in range(125):
        side=random.randrange(3);s=random.choice([-1,1]);a=random.uniform(-.45,.45);b=random.uniform(-.45,.45)
        if side==0:p=(x+s*w*.49,y+h*.5+a*h,z+b*d);q=(p[0]+s*.04,p[1]+random.uniform(-.15,.15),p[2]+random.uniform(-.11,.11))
        elif side==1:p=(x+a*w,y+h*.5+s*h*.48,z+b*d);q=(p[0]+random.uniform(-.15,.15),p[1]+s*.05,p[2]+random.uniform(-.15,.15))
        else:p=(x+a*w,y+h*.5+b*h,z+s*d*.48);q=(p[0]+random.uniform(-.13,.13),p[1]+random.uniform(-.12,.12),p[2]+s*.04)
        cyl(random.choice(['gold2','gold3','gold4','gold2']),p,q,.023,.013,5)
    for xx in [x-w*.25,x+w*.25]:
        box('gold3',(xx,y+h+.035,z),(.047,.05,d+.09))
        for ss in [-1,1]:box('gold3',(xx,y+h*.5,z+ss*d*.50),(.047,h+.04,.05))
def barrel(x,z):
    for i in range(5):
        a=[.42,.51,.55,.55,.51,.42];cyl('wood2',(x,i*.26,z),(x,(i+1)*.26,z),a[i],a[i+1],18)
    for j in range(18):
        t=2*pi*j/18
        for i in range(5):
            a=[.425,.515,.555,.555,.515,.425]
            cyl('wood4',(x+a[i]*cos(t),i*.26,z+a[i]*sin(t)),(x+a[i+1]*cos(t),(i+1)*.26,z+a[i+1]*sin(t)),.012,.012,5)
    for y,r in [(.22,.51),(1.06,.51)]:cyl('steel',(x,y-.06,z),(x,y+.06,z),r+.035,r+.035,18)
    cyl('wood3',(x,1.29,z),(x,1.34,z),.42,.42,18)
def crate(x,z):
    box('wood',(x,.45,z),(.9,.9,.9))
    for side in [-1,1]:
        for y in [.10,.80]:box('wood3',(x,y,z+side*.46),(.94,.15,.09))
        for x0 in [x-.40,x+.40]:box('wood3',(x0,.45,z+side*.46),(.15,.94,.10))
        box_beam('wood2',(x-.4,.12,z+side*.48),(x+.4,.80,z+side*.48),.10,.08)
def wheel(x,y,z):
    for i in range(18):
        a=2*pi*i/18;b=2*pi*(i+1)/18
        cyl('wood3',(x+.74*cos(a),y+.74*sin(a),z),(x+.74*cos(b),y+.74*sin(b),z),.09,.09,7)
    for i in range(8):
        a=2*pi*i/8;box_beam('wood2',(x,y,z),(x+.68*cos(a),y+.68*sin(a),z),.085,.10)
    cyl('steel',(x,y,z-.15),(x,y,z+.15),.14,.14,10);cyl('wood3',(x,y,z-.18),(x,y,z+.18),.10,.10,12)
def cart(x,z):
    box('wood4',(x,.90,z),(2.65,.18,1.57))
    for side in [-1,1]:
        for j in range(3):box('wood2',(x,1.03+j*.22,z+side*.78),(2.65,.20,.15))
        for xx in [x-1.22,x+1.22]:box('wood3',(xx,1.25,z+side*.80),(.17,.76,.18))
        wheel(x,.78,z+side*.98)
        box_beam('wood2',(x+1.12,.95,z+side*.60),(x+3,.43,z+side*.40),.15,.19)
    for side in [-1,1]:
        for j in range(3):box('wood',(x+side*1.33,1.03+j*.22,z),(.15,.20,1.56))
    ell('gold',(x,1.65,z),(1.18,.46,.70),18,9)
    for i in range(200):
        a=random.uniform(-1.12,1.12);b=random.uniform(-.66,.66);y=1.63+.42*math.sqrt(max(0,1-(a/1.18)**2-(b/.73)**2))
        cyl(random.choice(['gold2','gold3','gold4']),(x+a,y,z+b),(x+a+random.uniform(-.21,.21),y+.035,z+b+random.uniform(-.19,.19)),.021,.009,5)
# front area side decorations avoid center path and pens
bale(-5.65,0,4.35);bale(-7.3,0,4.35);bale(-6.48,1.02,4.35,1.67,1.03,1.12)
barrel(4.55,3.95);crate(5.75,4.72);cart(7.5,4.2);bale(6.6,0,2.8,1.35,.90,1.02)
for i in range(4):bale(-31+i*1.65,0,24,1.4,.95,1.0)

def fence_line(a,b,step=2.25):
    a=Vector(a);b=Vector(b);n=max(1,math.ceil((a-b).length/step))
    for i in range(n+1):
        p=a.lerp(b,i/n);box('wood3',(p.x,.67,p.z),(.18,1.34,.18));box('wood2',(p.x,1.38,p.z),(.22,.10,.22))
    for y in [.48,.99]:
        box_beam('wood2',(a.x,y,a.z),(b.x,y,b.z),.14,.16)
def fence(cx,cz,ex,ez):
    p=[(cx-ex,0,cz-ez),(cx+ex,0,cz-ez),(cx+ex,0,cz+ez),(cx-ex,0,cz+ez)]
    for i in range(4):fence_line(p[i],p[(i+1)%4])
for cx,z,ex,ez in [(-19,22,8,6),(-21,9,7,5),(-6,21,4.4,4.7),(-5,10,4,3.7),(7,20,4,10),(20,8,6,5),(20,23,6,6)]:fence(cx,z,ex,ez)
# barn decorative fences either side, leaving path and access to pens
for a,b in [((-10,0,2),(-10,0,5.7)),((-10,0,5.7),(-3.2,0,5.7)),((10.8,0,2),(10.8,0,5.7)),((10.8,0,5.7),(3.4,0,5.7))]:fence_line(a,b)
# trees with branching trunks and organic clusters
def tree(x,z,h=5.1):
    cyl('wood4',(x,0,z),(x,h*.73,z),.29,.11,11)
    for i in range(7):
        a=i*2*pi/7;end=(x+cos(a)*h*.29,h*(.63+random.uniform(-.04,.10)),z+sin(a)*h*.29)
        cyl('wood',(x,h*.32,z),end,.12,.045,9)
    for i in range(27):
        a=random.uniform(0,2*pi);r=random.uniform(.25,h*.36);y=h*random.uniform(.64,1.02)
        size=random.uniform(.47,.80);ell(random.choice(['leaf','leaf2','leaf2','leaf3','leaf4']),(x+cos(a)*r,y,z+sin(a)*r),(size*1.12,size*.90,size),10,6)
for tup in [(-10.6,-.6,5.5),(10.6,-.7,5.4),(-34,17,5.6),(33,22,5),(-32,5,5.8),(32,5,5.2),(-15,1,5.2),(15,0,5.3),(-33,38,5.1),(32,40,5.4)]:tree(*tup)
# pond with irregular rounded edge and reeds
ell('dirt2',(20,.025,24),(3.7,.07,2.65),28,5)
ell('water',(20,.071,24),(3.5,.055,2.44),28,5)
for i in range(9):
    a=2*pi*i/9;ell('water2',(20+2.6*cos(a),.133,24+1.65*sin(a)),(.31,.01,.065),10,4)
# crop garden
for i in range(8):
    z=15+i*1.35;box('dirt2',(30,.04,z),(9.5,.08,.72))
    for j in range(10):
        x=25.7+j*.94
        for a in [-.8,0,.8]:
            ell('leaf2' if j%2 else 'leaf',(x+a*.13,.26,z),(.14,.26,.12),7,5)
# front path (no raised collision), grass islands, and detail
# broad tan path from entrance to doors
box('grass',(0,-.015,18),(73,.045,48))
quad('dirt',[(-2.4,.073,3.1),(2.4,.073,3.1),(2.95,.073,10),(-2.95,.073,10)],.015)
for i in range(28):
    x=random.uniform(-2.45,2.45);z=random.uniform(3.2,9.3)
    ell(random.choice(['stone','stone2','dirt2']),(x,.105,z),(random.uniform(.07,.20),.035,random.uniform(.06,.14)),8,4)
def tuft(x,z):
    for i in range(5):
        a=random.uniform(0,2*pi);h=random.uniform(.13,.40);w=random.uniform(.045,.10)
        dx=cos(a);dz=sin(a);v=[(x-dz*w,.035,z+dx*w),(x+dz*w,.035,z-dx*w),(x+dx*h*.45,h,z+dz*h*.45)]
        add(random.choice(['grass','grass2','grass3','grass4']),v,[(0,1,2)])
def daisy(x,z):
    y=random.uniform(.16,.29);cyl('grass4',(x,0,z),(x,y,z),.016,.009,5)
    for j in range(5):
        a=2*pi*j/5;ell('flower',(x+.105*cos(a),y+.02,z+.105*sin(a)),(.067,.026,.067),7,4)
    ell('center',(x,y+.035,z),(.059,.035,.059),8,4)
for i in range(1200):
    x=random.uniform(-11.8,11.8);z=random.uniform(-4.2,7.7)
    if abs(x)<3.1 and z>2.8:continue
    if abs(x)<5.05 and -4.5<z<2.8:continue
    tuft(x,z)
    if i%22==0:daisy(x,z)
for i in range(600):
    x=random.uniform(-33,34);z=random.uniform(0,40)
    if abs(x)<3.4:continue
    tuft(x,z)
    if i%35==0:daisy(x,z)
# low organic landscaping under props, no floating circular diorama
# Create nodes grouped by geography/material, recalc normals via bmesh to correct closed shells.
import bmesh
rotor=bpy.data.objects.new('WindRotor',None);bpy.context.collection.objects.link(rotor);rotor.location=(wx,-(wz+1.0),8.0)
for (g,k),(vs,fs,sm) in batches.items():
    if not vs:continue
    me=bpy.data.meshes.new(g+'_'+k);me.from_pydata(vs,[],fs);me.materials.append(mats[k]);me.validate();me.update()
    for poly,flag in zip(me.polygons,sm):poly.use_smooth=flag
    obj=bpy.data.objects.new(g+'_'+k,me);bpy.context.collection.objects.link(obj)
    if g=='Rotor':obj.parent=rotor
    # Recalculate normals on disconnected components.
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free()
# wind rotor animation export; Godot loop, no blend discontinuity
rotor.rotation_mode='XYZ'
for frame in [1,25,49,73,97]:
    rotor.rotation_euler[1]=(frame-1)/96*2*pi;rotor.keyframe_insert(data_path='rotation_euler',frame=frame)
if rotor.animation_data and rotor.animation_data.action:
    rotor.animation_data.action.name='WindmillSpin'
    # linear handles (compatible across Blender versions)
    try:
        for fc in rotor.animation_data.action.fcurves:
            for kp in fc.keyframe_points:kp.interpolation='LINEAR'
    except AttributeError:pass
bpy.context.scene.frame_start=1;bpy.context.scene.frame_end=97
bpy.context.scene.frame_set(1)
target=os.path.abspath('farm210/assets/bonus/farm_environment.glb')
bpy.ops.export_scene.gltf(filepath=target,export_format='GLB',export_animations=True,export_yup=True)
print('FARM GLB',os.path.getsize(target))
# render central farm from the front three-quarter view (asset itself does not contain render lighting)
bpy.ops.mesh.primitive_plane_add(size=90,location=(0,-12,-.05));bpy.context.object.data.materials.append(mats['grass'])
bpy.ops.object.camera_add(location=(17,-25,14));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,3.4))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=25.5;bpy.context.scene.camera=cam
bpy.ops.object.light_add(type='AREA',location=(-10,-16,18));bpy.context.object.data.energy=3300;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=12;bpy.context.object.rotation_euler=(Vector((0,0,4))-bpy.context.object.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.light_add(type='SUN',location=(0,0,10));bpy.context.object.rotation_euler=(.42,-.45,-.75);bpy.context.object.data.energy=3.0
scene=bpy.context.scene;scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.55,.65,.78,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.55;scene.render.engine='CYCLES';scene.cycles.samples=48;scene.cycles.use_denoising=False;scene.render.resolution_x=960;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.filepath=os.path.abspath('farm210/farm_preview.png')
scene.view_settings.view_transform='AgX';scene.view_settings.exposure=.5
bpy.ops.render.render(write_still=True)
