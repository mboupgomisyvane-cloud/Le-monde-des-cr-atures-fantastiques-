extends RefCounted
# Compact, traversable desert: five captive territories, ruins, oasis, boss arena.
var b
var sand: Material
var stone: Material
var gold: Material
var blue: Material
func build(builder) -> void:
    b=builder
    sand=b.color_mat("ch5_trail",Color("#dec091"))
    stone=b.color_mat("ch5_sandstone",Color("#bb905d"))
    gold=b.color_mat("ch5_gold",Color("#e4a449"))
    blue=b.color_mat("ch5_sapphire",Color("#348fd1"),.65)
    b._terrain(108,168,4)
    # Landmarks are built outside captive patrol routes and the main north-south path.
    for z in range(-140,141,14):
        for x in [-5.0,5.0]:
            b.cylinder(Vector3(x,.23,z),.42,.46,stone)
            if posmod(z,28)==0: b.crystal(Vector3(x,.45,z),.55,Color("#efc36d"))
    for i in range(55):
        var x: float=b.rng.randf_range(42.0,98.0)*(-1 if i%2==0 else 1)
        var z: float=b.rng.randf_range(-155,155)
        var p: Vector3=b.place(x,z)
        var r: float=b.rng.randf_range(2.0,6.0)
        var h: float=b.rng.randf_range(1.0,3.5)
        b.cylinder(p+Vector3(0,h*.5,0),r,h,stone,null,r*.55)
        b.barrier(p+Vector3(0,h*.5,0),Vector3(r*1.1,h,r*1.1))
    # Shallow decorative oasis with solid bank; no invisible pits.
    var water: Material=b.color_mat("ch5_oasis",Color("#43a7aa"),.16)
    b.cylinder(Vector3(38,.03,85),10.0,.07,water,null,9.7)
    for i in range(10):
        var a:=i*TAU/10
        var p:=Vector3(38+cos(a)*11.5,0,85+sin(a)*11.5)
        var h: float=b.rng.randf_range(3.4,5.5)
        b.cylinder(p+Vector3(0,h*.5,0),.35,h,stone,null,.23)
        b.barrier(p+Vector3(0,h*.5,0),Vector3(.65,h,.65))
        for j in range(6):
            var leaf: MeshInstance3D=b.cylinder(p+Vector3(cos(j*TAU/6)*1.0,h,sin(j*TAU/6)*1.0),.2,2.4,b.color_mat("ch5_palm",Color("#486c3d")),null,.04)
            leaf.rotation=Vector3(.95,j*TAU/6,0)
    # Three monumental silhouettes leading toward the arena.
    for z in [53.0,-32.0,-96.0]:
        for x in [-32.0,32.0]:
            b.box(Vector3(x,.5,z),Vector3(5,1,5),stone,true)
            b.box(Vector3(x,4.0,z),Vector3(2.4,6,2.4),stone,true)
            b.cylinder(Vector3(x,7.8,z),1.85,1.8,gold,null,.4)
            b.crystal(Vector3(x,8.7,z),1.4,Color("#61c8ff"))
    # Wide boss arena with an open entrance and exit. Blue and gold reference the original scarab.
    b.cylinder(Vector3(0,.04,-125),19.0,.08,sand)
    for i in range(12):
        var a:=i*TAU/12
        if i in [3,9]: continue
        var p:=Vector3(cos(a)*20.0,0,-125+sin(a)*20.0)
        b.box(p+Vector3(0,.4,0),Vector3(3.5,.8,3.5),gold,true)
        b.box(p+Vector3(0,2.8,0),Vector3(1.8,4.0,1.8),stone,true)
        b.crystal(p+Vector3(0,4.8,0),1.5,Color("#38b9fd"))
    for x in [-7.0,7.0]:
        b.box(Vector3(x,4,-153),Vector3(3,8,3),stone,true)
        b.crystal(Vector3(x,8,-153),2.0,Color("#58d6ff"))
