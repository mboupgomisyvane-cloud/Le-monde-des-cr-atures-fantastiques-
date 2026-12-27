extends Node3D
var opened := false
var material: ShaderMaterial
var energy: MeshInstance3D
var lock_body: StaticBody3D
var shards: Array[Node3D] = []
var glyphs: Array[MeshInstance3D] = []
var light: OmniLight3D
var t := 0.0
const WIDTH := 2.85

func _ready() -> void:
    name = "Porte des mondes"
    var stone := _mat(Color("#203b57"),.8,.25)
    var gold := _mat(Color("#c5a263"),.44,.50)
    var blue := _mat(Color("#50d8ff"),.33,.15,1.8)
    # Original octagonal fantasy arch; layered carved stone, floating crystals.
    for side in [-1,1]:
        _box(Vector3(side*3.35,.20,0),Vector3(1.7,.4,2.4),stone)
        _box(Vector3(side*3.35,1.9,0),Vector3(0.9,3.8,1.15),stone)
        _box(Vector3(side*3.35,3.8,0),Vector3(1.35,.33,1.35),gold)
        _box(Vector3(side*3.35,2.4,-.62),Vector3(.20,2.3,.12),blue)
        var column:=StaticBody3D.new()
        column.position=Vector3(side*3.35,1.9,0)
        var col:=CollisionShape3D.new()
        var cshape:=BoxShape3D.new()
        cshape.size=Vector3(.85,3.8,1.12)
        col.shape=cshape
        column.add_child(col)
        add_child(column)
    for i in range(12):
        var a := i*TAU/12
        var n := _box(Vector3(cos(a)*3.04,3.2+sin(a)*3.04,0),Vector3(.76,1.52,1.02),stone)
        n.rotation.z = a
        var strip := _box(Vector3(cos(a)*2.77,3.2+sin(a)*2.77,.57),Vector3(.16,.88,.14),gold)
        strip.rotation.z = a
        var mark := MeshInstance3D.new()
        var gm := PrismMesh.new()
        gm.size = Vector3(.20,.44,.10)
        mark.mesh = gm
        mark.material_override = blue
        mark.position = Vector3(cos(a)*3.08,3.2+sin(a)*3.08,.61)
        mark.rotation.z = a+PI/2
        add_child(mark)
        glyphs.append(mark)
    for side in [-1,1]:
        var shard := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radial_segments = 5
        sphere.rings = 2
        sphere.radius = .34
        sphere.height = 1.15
        shard.mesh = sphere
        shard.material_override = blue
        shard.position = Vector3(side*3.35,4.7,0)
        add_child(shard)
        shards.append(shard)
    energy = MeshInstance3D.new()
    var quad := QuadMesh.new()
    quad.size = Vector2(5.58,5.58)
    energy.mesh = quad
    energy.position.y = 3.2
    var sh := Shader.new()
    sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool opened = false;
void fragment(){
 vec2 p = (UV-.5)*2.0;float r=length(p);
 if(r>1.0) discard;
 float a=atan(p.y,p.x);
 float spin=sin(18.0*r-5.0*a+TIME*3.2+sin(a*4.0+TIME)*1.5);
 float bands=pow(max(0.0,spin),4.0);
 float ring=smoothstep(.72,.99,r)*(.65+.35*sin(TIME*3.0+a*9.0));
 float core=pow(1.0-r,2.8);
 vec3 c=mix(vec3(.015,.095,.24),vec3(.08,.73,.96),.25+bands*.48);
 c+=vec3(.21,.60,1.0)*ring+vec3(.12,.38,.55)*core;
 if(!opened){c=vec3(.035,.065,.09)+vec3(.13,.25,.27)*ring*.4;}
 ALBEDO=c;EMISSION=c*(opened?1.3:.12);
}
"""
    material = ShaderMaterial.new()
    material.shader = sh
    energy.material_override = material
    add_child(energy)
    lock_body = StaticBody3D.new()
    lock_body.position = Vector3(0,2.9,0)
    add_child(lock_body)
    var cs := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(5.6,5.8,.55)
    cs.shape = shape
    lock_body.add_child(cs)
    light = OmniLight3D.new()
    light.position = Vector3(0,3.25,.25)
    light.light_color = Color("#38c8ff")
    light.omni_range = 11
    light.light_energy = 1.3
    add_child(light)
    set_open(opened)

func _mat(c: Color,r: float,m: float,e := 0.0) -> StandardMaterial3D:
    var s := StandardMaterial3D.new()
    s.albedo_color=c
    s.roughness=r
    s.metallic=m
    if e>0:
        s.emission_enabled=true
        s.emission=c
        s.emission_energy_multiplier=e
    return s

func _box(p: Vector3,s: Vector3,m: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size=s
    node.mesh=b
    node.material_override=m
    node.position=p
    add_child(node)
    return node

func set_open(value: bool) -> void:
    opened = value
    if material != null: material.set_shader_parameter("opened",value)
    if lock_body != null:
        lock_body.collision_layer = 0 if value else 1
        lock_body.collision_mask = 0
    if light != null: light.visible = value
    for glyph in glyphs: glyph.visible = value

func _process(delta: float) -> void:
    t += delta
    for i in shards.size():
        shards[i].position.y = 4.65+.2*sin(t*2.0+i*PI)
        shards[i].rotation.y += delta*.8
    if opened and light != null: light.light_energy=1.25+.28*sin(t*3.0)
