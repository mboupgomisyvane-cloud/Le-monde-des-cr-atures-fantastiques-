extends RefCounted
# Olympe : six cours reliées par une pente praticable, architecture originale.
var b: RefCounted
const Quality=preload("res://scripts/visual_quality.gd")
var marble: Material
var gold: Material
var stone: Material
var green: Material
var trunk: Material
var water: Material
const DECOR_BASE := "res://assets/glb/"
const DECOR_TEMPLE := "CH6-Decor-Temple-Olympe.glb"
const DECOR_PALACE := "CH6-Decor-Palais-Divin.glb"
const DECOR_STATUE := "CH6-Decor-Statue-Divine.glb"
const DECOR_ISLAND := "CH6-Decor-Ile-Flottante.glb"
const DECOR_MOUNTAIN := "CH6-Decor-Massif-Olympe.glb"

func _decor(root: Node3D, file: String) -> bool:
    if not ResourceLoader.exists(DECOR_BASE + file): return false
    var scene := load(DECOR_BASE + file) as PackedScene
    if scene == null:
        push_error("Missing CH6 original decor: " + file)
        return false
    var model := scene.instantiate() as Node3D
    if model == null: return false
    root.add_child(model)
    root.set_meta("decor_glb", file)
    return true

func _scenery(p: Vector3, file: String, scale_factor: float = 1.0) -> Node3D:
    var root := Node3D.new()
    root.name = file.get_basename()
    b.world.add_child(root)
    root.position = p
    root.scale = Vector3.ONE * scale_factor
    _decor(root,file)
    return root

func build(builder: RefCounted) -> void:
    b=builder
    b._terrain(108,168,4)
    marble=b.color_mat("olympe_marbre",Color("#eee9dc"))
    gold=b.color_mat("olympe_or",Color("#d8ac54"))
    stone=b.color_mat("olympe_pierre",Color("#9a9daf"))
    green=b.color_mat("olympe_olivier",Color("#597f53"))
    trunk=b.color_mat("olympe_tronc",Color("#78604b"))
    var sh:=Shader.new()
    sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
void fragment(){float v=sin(UV.y*42.0+TIME*5.0+sin(UV.x*23.0)*2.0); ALBEDO=mix(vec3(.18,.48,.78),vec3(.86,.98,1.),smoothstep(-.4,.8,v)); EMISSION=ALBEDO*.32;}
"""
    water=ShaderMaterial.new()
    water.shader=sh
    # Marble processional avenue follows the actual terrain. No hidden obstacles.
    var walk:=ShaderMaterial.new()
    walk.shader=preload("res://shaders/procession.gdshader")
    walk.set_shader_parameter("details",Quality.texture_for("relief",false))
    # Match the underlying four-metre triangulation on every ramp.
    # A continuous surface prevents coplanar joins and replaces 75 box draw calls.
    var avenue:=SurfaceTool.new()
    avenue.begin(Mesh.PRIMITIVE_TRIANGLES)
    for z in range(-156,148,4):
        for i in [0,1,2,1,3,2]:
            var px:float=-4.5 if i%2==0 else 4.5
            var pz:float=float(z)+(4.0 if i>1 else 0.)
            avenue.add_vertex(b.place(px,pz)+Vector3.UP*.055)
    avenue.generate_normals()
    avenue.index()
    var road:=MeshInstance3D.new()
    road.name="Voie des temples"
    road.mesh=avenue.commit()
    road.material_override=walk
    road.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    b.world.add_child(road)
    for i in range(5):
        var z:float=[110.,65.,20.,-28.,-78.][i]
        var side:float=-1.0 if i%2==0 else 1.0
        _temple(b.place(side*44,z),false)
        _statue(b.place(-side*13,z+4),i)
        for k in range(4):
            _olive(b.place(-side*(17+k*4),z-14))
        # Celestial fountain in the opposite court, away from quest positions.
        _fountain(b.place(-side*40,z+5))
    _temple(b.place(0,-153),true)
    _statue(b.place(-11,-139),5)
    _statue(b.place(11,-139),6)
    for i in range(7):
        var side:float=-1.0 if i%2==0 else 1.0
        var z:=130.0-i*43.0
        var p:=Vector3(side*(114.0+float(i%3)*15.0),24.0+float(i%4)*8.0,z)
        _island(p,i)
    # Four layered alpine horizons beyond the traversal barriers.
    for i in range(4):
        var side := -1.0 if i%2==0 else 1.0
        var massif := _scenery(Vector3(side*(165.0+i*10.0),-6.0,95.0-float(i)*77.0),DECOR_MOUNTAIN,1.42)
        massif.rotation.y = side*.73
    for i in range(5):
        _lightning(Vector3(89.0 if i%2==0 else -89.0,55.0+i*4.0,112.0-i*51))
    # Continuous high rail at the outer edge, including the elevated terrain.
    b.barrier(Vector3(-103,35,0),Vector3(1,110,336))
    b.barrier(Vector3(103,35,0),Vector3(1,110,336))
    b.barrier(Vector3(0,35,-166),Vector3(216,110,1))
    b.barrier(Vector3(0,35,166),Vector3(216,110,1))

func _temple(p: Vector3,palace:bool) -> void:
    var root:=Node3D.new()
    root.name="Palais divin" if palace else "Temple antique"
    b.world.add_child(root)
    root.position=p
    var w:=25.0 if palace else 16.0
    var d:=12.0 if palace else 11.0
    var h:=10.0 if palace else 7.0
    # Original GLB contains the architectural geometry; invisible collision shapes
    # preserve the central passage and block only actual columns and walls.
    if _decor(root, DECOR_PALACE if palace else DECOR_TEMPLE):
        for x in [-1,1]:
            for z in [-1,1]:
                for i in range(3 if palace else 2):
                    var px:float=x*(w*.42-i*2.7)
                    var pz:float=z*d*.42
                    b.barrier(p+Vector3(px,h*.5+.5,pz),Vector3(1.34,h,1.34))
            b.barrier(p+Vector3(x*w*.45,h*.5,-d*.01),Vector3(.60,h,d*.60))
        return
    # The central palace gateway remains open; its sides are solid.
    b.box(Vector3(0,-.18,d*.1),Vector3(w+4,.3,d+5),marble,false,root)
    for j in range(3):
        b.box(Vector3(0,.08+j*.10,-d*.35),Vector3(w+2-j*.6,.14,d*.65-j*.55),marble,false,root)
    for x in [-1,1]:
        for z in [-1,1]:
            for i in range(3 if palace else 2):
                var px:float=x*(w*.42-i*2.7)
                var pz:float=z*d*.42
                b.cylinder(Vector3(px,.25,pz),.87,.5,gold,root)
                b.cylinder(Vector3(px,h*.5+.5,pz),.60,h,marble,root,.48)
                b.cylinder(Vector3(px,h+.65,pz),.80,.4,gold,root)
                b.box(Vector3(px,h*.5+.5,pz),Vector3(1.05,h,1.05),marble,true,root)
        b.box(Vector3(x*w*.45,h*.5,-d*.08),Vector3(.60,h,d*.48),marble,true,root)
    b.box(Vector3(0,h+1.12,0),Vector3(w+1,1.0,d+1),marble,false,root)
    b.box(Vector3(0,h+1.72,0),Vector3(w+1.6,.25,d+1.6),gold,false,root)
    # Triangle pediment and two roof planes.
    var roof_h:=h+1.8
    for side in [-1,1]:
        var slab:Node3D=b.box(Vector3(side*w*.25,roof_h+1.6,0),Vector3(w*.56,.42,d+2),gold,false,root)
        slab.rotation.z=-side*atan2(3.2,w*.5)
    for front in [-1,1]:
        var tm:=SurfaceTool.new()
        tm.begin(Mesh.PRIMITIVE_TRIANGLES)
        var verts:=[Vector3(-w*.5,roof_h,front*d*.5),Vector3(0,roof_h+3.2,front*d*.5),Vector3(w*.5,roof_h,front*d*.5)]
        for idx in ([0,1,2] if front>0 else [2,1,0]): tm.add_vertex(verts[idx])
        tm.generate_normals()
        var triangle:=MeshInstance3D.new()
        triangle.mesh=tm.commit()
        triangle.material_override=marble
        root.add_child(triangle)
        b.crystal(Vector3(0,roof_h+.7,front*(d*.5+.15)),1.6,Color("#91dfff"),root)

func _statue(p:Vector3,i:int) -> void:
    var root:=Node3D.new()
    b.world.add_child(root)
    root.position=p
    root.name="Statue monumentale %d"%i
    if _decor(root,DECOR_STATUE):
        b.barrier(p+Vector3(0,.45,0),Vector3(3.0,.9,3.0))
        b.barrier(p+Vector3(0,2.4,0),Vector3(1.6,3.0,1.35))
        return
    b.box(Vector3(0,.45,0),Vector3(3.0,.9,3.0),stone,true,root)
    b.cylinder(Vector3(0,2.4,0),1.0,3.1,marble,root,.58)
    b.cylinder(Vector3(0,4.55,0),.64,1.35,marble,root,.84)
    _sphere(root,Vector3(0,5.75,0),Vector3(.78,1.0,.78),marble)
    b.cylinder(Vector3(1.15,3.65,0),.10,5.4,gold,root)
    b.crystal(Vector3(1.15,6.1,0),1.1,Color("#e9d496"),root)

func _sphere(parent:Node3D,p:Vector3,s:Vector3,mat:Material) -> void:
    var m:=MeshInstance3D.new()
    var mesh:=SphereMesh.new()
    mesh.radial_segments=10
    mesh.rings=5
    m.mesh=mesh
    m.material_override=mat
    m.position=p
    m.scale=s
    parent.add_child(m)

func _olive(p:Vector3) -> void:
    b.cylinder(p+Vector3(0,.9,0),.20,1.8,trunk,null,.13)
    for i in range(3):
        _sphere(b.world,p+Vector3(cos(i*TAU/3)*.65,2.0+i*.22,sin(i*TAU/3)*.65),Vector3(1.8,1.4,1.8),green)

func _fountain(p:Vector3) -> void:
    b.cylinder(p+Vector3(0,.27,0),3.0,.54,marble)
    b.cylinder(p+Vector3(0,.58,0),2.65,.12,water)
    b.cylinder(p+Vector3(0,1.4,0),.46,2.5,gold)
    b.cylinder(p+Vector3(0,2.65,0),1.15,.22,marble)
    b.crystal(p+Vector3(0,2.8,0),1.4,Color("#7fdaff"))
    
func _island(p:Vector3,i:int) -> void:
    var island := _scenery(p,DECOR_ISLAND)
    island.rotation.y = .17*i
    if not island.has_meta("decor_glb"):
        b.cylinder(p,10.0,9.0,stone,null,14.0)
        b.cylinder(p+Vector3(0,-8,0),.2,8.0,stone,null,10.0)
        b.cylinder(p+Vector3(0,4.7,0),14.0,.7,green)
        for j in range(3):
            _olive(p+Vector3(-6+j*5.0,5.0,0))
    var fall:Node3D=b.box(p+Vector3(0,-8.0,13.2).rotated(Vector3.UP,.17*i),Vector3(3.1,26,.36),water)
    fall.rotation.y=.17*i
    b.crystal(p+Vector3(4,5,4),2.7,Color("#8cddff"))

func _lightning(p:Vector3) -> void:
    var shader:=Shader.new()
    shader.code="""shader_type spatial;
render_mode unshaded;
varying float phase;
void vertex(){phase=MODEL_MATRIX[3].z;}
void fragment(){float pulse=.25+.75*pow(.5+.5*sin(TIME*1.1+phase),8.); ALBEDO=vec3(.39,.73,1.); EMISSION=ALBEDO*pulse*1.7;}
"""
    var mat:=ShaderMaterial.new()
    mat.shader=shader
    var prev:=p
    for j in range(7):
        var next:=p+Vector3(sin(j*2.7)*2.1,-float(j+1)*2.3,cos(j*1.8)*1.0)
        var a:Vector3=(prev+next)*.5
        var piece:MeshInstance3D=b.cylinder(a,.065,prev.distance_to(next),mat)
        piece.basis=Basis(Quaternion(Vector3.UP,(next-prev).normalized()))
        prev=next


