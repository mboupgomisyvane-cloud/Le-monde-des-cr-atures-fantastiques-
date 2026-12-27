extends RefCounted
# Small original stylized stand-ins used only when a supplied GLB is unavailable.
static func material(c: Color, glow := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color=c
    m.roughness=.55
    if glow>0:
        m.emission_enabled=true
        m.emission=c
        m.emission_energy_multiplier=glow
    return m

static func ball(p: Node3D, pos: Vector3, size: Vector3, m: Material, low := false) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var sph := SphereMesh.new()
    sph.radius=.5
    sph.height=1.0
    sph.radial_segments=9 if low else 16
    sph.rings=5 if low else 8
    n.mesh=sph
    n.scale=size
    n.position=pos
    n.material_override=m
    p.add_child(n)
    return n

static func limb(p: Node3D,a: Vector3,b: Vector3,r: float,m: Material,tip: float=-1.0) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var c := CylinderMesh.new()
    c.radial_segments=8
    c.bottom_radius=r
    c.top_radius=r if tip<0 else tip
    c.height=a.distance_to(b)
    n.mesh=c
    n.material_override=m
    p.add_child(n)
    n.position=(a+b)/2
    n.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
    return n

static func eye(p: Node3D,pos: Vector3,size: float, color: Color) -> void:
    ball(p,pos,Vector3.ONE*size,material(color,0.5))
    ball(p,pos+Vector3(0,size*.05,-size*.30),Vector3.ONE*size*.48,material(Color("#0c1722")))

static func build(root: Node3D, kind: String, height: float) -> Node3D:
    var a := Node3D.new()
    a.name="ModeleProvisoire"
    root.add_child(a)
    var teal := material(Color("#3a8b99"))
    var silver := material(Color("#b1c7d0"))
    var dark := material(Color("#26394f"))
    var cyan := material(Color("#51f6ff"),1.8)
    var gold := material(Color("#edb35b"),.25)
    match kind:
        "tortue":
            var shell := material(Color("#547e52"))
            ball(a,Vector3(0,.60,0),Vector3(1.7,.98,2.1),shell,true)
            ball(a,Vector3(0,.28,0),Vector3(1.35,.40,1.8),teal)
            ball(a,Vector3(0,.48,-1.03),Vector3(.58,.50,.70),teal)
            for s in [-1,1]:
                eye(a,Vector3(s*.23,.57,-1.24),.14,Color("#d4f5a1"))
                for z in [-.63,.65]:
                    var fin:=ball(a,Vector3(s*.82,.24,z),Vector3(.75,.20,.43),teal)
                    fin.rotation.y=s*.37
            for i in range(6):
                var ang:=i*TAU/6
                ball(a,Vector3(cos(ang)*.5,.92,sin(ang)*.64),Vector3(.35,.15,.44),gold,true)
        "serpent":
            for i in range(15):
                var z:=i*.28
                var x:=sin(i*.46)*.38
                ball(a,Vector3(x,.41,z),Vector3(.55-i*.021,.53-i*.021,.55),teal)
                if i%2==0:
                    ball(a,Vector3(x,.69-i*.01,z),Vector3(.12,.07,.17),cyan)
            ball(a,Vector3(0,.49,-.16),Vector3(.75,.61,.8),dark)
            for s in [-1,1]:eye(a,Vector3(s*.29,.59,-.41),.15,Color("#65f9ff"))
        "baleine","requin":
            var shark:=kind=="requin"
            var skin:=dark if shark else teal
            ball(a,Vector3(0,.82,0),Vector3(1.45,1.55,3.8),skin)
            ball(a,Vector3(0,.34,-.25),Vector3(1.18,.63,2.85),silver)
            ball(a,Vector3(0,.7,-1.48),Vector3(.98,.80,1.0),skin)
            for s in [-1,1]:
                eye(a,Vector3(s*.58,.96,-1.4),.18,Color("#ff7585") if shark else Color("#b2f6ff"))
                var f:=ball(a,Vector3(s*.94,.48,.12),Vector3(1.30,.16,.68),skin)
                f.rotation.y=s*.42
                var tail:=ball(a,Vector3(s*.48,.81,2.02),Vector3(.99,.16,.77),skin)
                tail.rotation.y=s*-.50
                if shark:
                    for j in range(6):
                        limb(a,Vector3(s*.29,.49,-1.84+j*.03),Vector3(s*.29,.35,-1.84+j*.03),.05,silver,.0)
            var dorsal:=ball(a,Vector3(0,1.62,.26),Vector3(.17,1.16,.85),skin,true)
            dorsal.rotation.x=-.36
            if not shark:
                for i in range(10):
                    var x:=sin(i*2.35)*.45
                    ball(a,Vector3(x,1.49,cos(i*2.35)*1.13),Vector3(.14,.08,.14),cyan)
        "crabe":
            var shell:=material(Color("#bd6c39"))
            ball(a,Vector3(0,.34,0),Vector3(1.23,.56,.95),shell,true)
            for s in [-1,1]:
                for i in range(3):
                    var z:=i*.32-.37
                    limb(a,Vector3(s*.38,.35,z),Vector3(s*.94,.13,z-.13),.10,shell,.07)
                limb(a,Vector3(s*.34,.40,-.30),Vector3(s*.85,.45,-.66),.13,shell)
                ball(a,Vector3(s*.92,.47,-.77),Vector3(.50,.28,.40),shell)
                eye(a,Vector3(s*.24,.65,-.31),.20,Color("#ffd574"))
        "chat":
            var fur:=material(Color("#dba04b"))
            ball(a,Vector3(0,.42,0),Vector3(.50,.70,.85),fur)
            ball(a,Vector3(0,.78,-.34),Vector3(.57,.53,.55),fur)
            for s in [-1,1]:
                limb(a,Vector3(s*.18,.88,-.33),Vector3(s*.20,1.19,-.34),.13,fur,0)
                for z in [-.25,.25]:ball(a,Vector3(s*.19,.16,z),Vector3(.19,.32,.20),fur)
                eye(a,Vector3(s*.16,.79,-.56),.10,Color("#9efb75"))
            limb(a,Vector3(0,.51,.34),Vector3(0,.95,.75),.075,fur,.03)
        "gardien","loup":
            var fur:=material(Color("#324554"))
            ball(a,Vector3(0,.74,0),Vector3(.83,.88,1.84),fur)
            ball(a,Vector3(0,1.16,-.86),Vector3(.66,.62,.65),fur)
            ball(a,Vector3(0,1.02,-1.22),Vector3(.39,.36,.63),dark)
            for s in [-1,1]:
                limb(a,Vector3(s*.27,1.32,-.81),Vector3(s*.29,1.78,-.77),.16,fur,0)
                for z in [-.65,.62]: limb(a,Vector3(s*.28,.68,z),Vector3(s*.29,.08,z),.14,fur,.10)
                eye(a,Vector3(s*.23,1.20,-1.08),.14,Color("#ff6c78"))
            limb(a,Vector3(0,.8,.82),Vector3(0,.7,1.65),.14,fur,.045)
            for i in range(3):ball(a,Vector3(0,1.15,.12+i*.27),Vector3(.19,.32,.2),cyan,true)
        _:
            var cape:=material(Color("#214d91"))
            ball(a,Vector3(0,.95,0),Vector3(.58,.96,.45),cape)
            ball(a,Vector3(0,1.55,0),Vector3(.40,.41,.38),material(Color("#d1a483")))
            for s in [-1,1]:
                limb(a,Vector3(s*.2,.67,0),Vector3(s*.19,.10,0),.13,dark,.11)
                limb(a,Vector3(s*.30,1.20,0),Vector3(s*.43,.71,0),.11,cape,.08)
            ball(a,Vector3(0,1.70,.03),Vector3(.43,.23,.43),dark)
    # Normalize approximate reference height for the prototype visual.
    var bounds:=AABB()
    var init:=false
    for m in a.find_children("*","MeshInstance3D",true,false):
        var bb: AABB=(a.global_transform.affine_inverse()*m.global_transform)*m.get_aabb()
        bounds=bb if not init else bounds.merge(bb)
        init=true
    if init and bounds.size.y>.001:
        var sc:=height/bounds.size.y
        a.scale=Vector3.ONE*sc
        a.position=-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*sc
    return a
