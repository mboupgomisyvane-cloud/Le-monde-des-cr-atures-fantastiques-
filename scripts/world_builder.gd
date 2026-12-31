extends RefCounted
# Three deterministic semi-open biomes. Distances are in metres.
const FAUNA := "res://assets/faune/"
const Models = preload("res://scripts/model_assets.gd")
const Quality = preload("res://scripts/visual_quality.gd")
const Chapter3 = preload("res://scripts/chapter3_world.gd")
const Chapter4 = preload("res://scripts/chapter4_world.gd")
const Chapter5 = preload("res://scripts/chapter5_world.gd")
const Chapter7 = preload("res://scripts/chapter7_world.gd")
var station: RefCounted
const Chapter6 = preload("res://scripts/chapter6_world.gd")
const AmbientLife=preload("res://scripts/ambient_life.gd")
var life: RefCounted
var world: Node3D
var chapter := 1
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var scatter: Array[Dictionary] = []
var ambient: Array[Dictionary] = []
var materials := {}
var zone_meshes := {}
var tree_points: Array[Vector3] = []
var reserved: Array[Vector3] = []
var spawn := Vector3.ZERO
var exit := Vector3.ZERO

func build(root: Node3D, ch: int, occupied: Array[Vector3]) -> void:
    world = root
    chapter = ch
    reserved = occupied
    rng.seed = 7319 + ch * 700
    noise.seed = 714 + ch
    noise.frequency = 0.027
    noise.fractal_octaves = 3
    _environment()
    if ch == 1:
        spawn = Vector3(0,0.2,230)
        exit = Vector3(0,0,-230)
        _forest()
    elif ch == 2:
        spawn = Vector3(0,5.25,300)
        exit = Vector3(0,5,-300)
        _river()
    elif ch == 3:
        spawn = Vector3(0,.25,274)
        exit = Vector3(0,0,-286)
        Chapter3.new().build(self)
    elif ch==4:
        spawn=Vector3(0,.25,230)
        exit=Vector3(0,0,-244)
        Chapter4.new().build(self)
    elif ch==5:
        spawn=Vector3(0,.25,140)
        exit=Vector3(0,0,-155)
        Chapter5.new().build(self)
    elif ch==6:
        spawn=place(0,140)+Vector3.UP*.25
        exit=place(0,-155)
        Chapter6.new().build(self)
    else:
        spawn=Vector3(0,.25,140)
        exit=Vector3(0,0,-155)
        station=Chapter7.new()
        station.build(self)
    if ch<3: _fauna()
    life=AmbientLife.new()
    life.build(self)

func tick_life(delta: float, hero: Vector3) -> void:
    if station!=null: station.tick(delta)
    if life!=null: life.tick(delta,hero)

func path_x(z: float) -> float:
    return sin(z*0.020)*20.0 + sin(z*0.042)*8.0

func height_at(x: float, z: float) -> float:
    if chapter==7: return 0.0
    if chapter==6:
        var h6:=5*(1-smoothstep(75,95,z))+6*(1-smoothstep(30,50,z))+6*(1-smoothstep(-18,2,z))+6*(1-smoothstep(-63,-43,z))+7*(1-smoothstep(-110,-90,z))
        return h6+smoothstep(54,101,absf(x))*(16+14*absf(noise.get_noise_2d(x,z)))
    if chapter == 4: return 0.0
    if chapter == 5:
        return (1.3+1.6*sin(z*.058+x*.038))*smoothstep(36.0,73.0,absf(x))
    if chapter == 3:
        # Keep gateways, village, cemetery and castle traversable; rolling ground only in the woods.
        if z < -20.0 or z > 136.0: return 0.0
        var fade:=smoothstep(-20.0,12.0,z)*(1.0-smoothstep(104.0,136.0,z))
        var h3:=noise.get_noise_2d(x,z)*1.8*fade*smoothstep(7.0,22.0,absf(x))
        for p in reserved:
            h3*=smoothstep(3.0,8.0,Vector2(x-p.x,z-p.z).length())
        return h3
    if chapter == 2:
        var shore := absf(x) - 48.0
        if shore < 0:
            return -3.2 - 0.7*cos(z*0.022)
        return minf(16.0, shore*0.36) + noise.get_noise_2d(x,z)*3.0 - 0.7
    var path_distance := absf(x-path_x(z))
    var h := noise.get_noise_2d(x,z)*8.0 + 1.4*sin(z*0.018) + 1.2*cos(x*0.038)
    var factor := smoothstep(5.0,19.0,path_distance)
    h *= factor
    for p in reserved:
        var d := Vector2(x-p.x,z-p.z).length()
        if d < 8.0:
            h *= smoothstep(3.0,8.0,d)
    return h

func place(x: float,z: float) -> Vector3:
    return Vector3(x,height_at(x,z),z) if chapter != 2 else Vector3(x,5,z)

func _environment() -> void:
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.sky = Sky.new()
    var sky := ProceduralSkyMaterial.new()
    sky.sky_top_color = Color("#183b59") if chapter == 1 else Color("#316b96")
    sky.sky_horizon_color = Color("#9fc9b4") if chapter == 1 else Color("#b5dce1")
    sky.ground_bottom_color = Color("#142b22")
    sky.ground_horizon_color = Color("#8ab9a8")
    sky.sun_angle_max = 16.0
    if chapter==3:
        sky.sky_top_color=Color("#101b40")
        sky.sky_horizon_color=Color("#465b80")
        sky.ground_bottom_color=Color("#16202e")
        sky.ground_horizon_color=Color("#2b3d58")
        sky.sun_angle_max=0.0
    if chapter==4:
        sky.sky_top_color=Color("#294d83")
        sky.sky_horizon_color=Color("#e5bcb1")
        sky.ground_bottom_color=Color("#414a66")
    if chapter==5:
        sky.sky_top_color=Color("#4385b2")
        sky.sky_horizon_color=Color("#f5d6a0")
        sky.ground_bottom_color=Color("#79512f")
        sky.ground_horizon_color=Color("#dca96c")
    if chapter==7:
        sky.sky_top_color=Color("#102342")
        sky.sky_horizon_color=Color("#936674")
        sky.ground_bottom_color=Color("#0b1626")
        sky.ground_horizon_color=Color("#62495d")
    if chapter==6:
        sky.sky_top_color=Color("#477fb8")
        sky.sky_horizon_color=Color("#e6e9ff")
        sky.ground_bottom_color=Color("#879bbe")
        sky.ground_horizon_color=Color("#cfd8ed")
    e.sky.sky_material = sky
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color("#c1d9e3")
    e.ambient_light_energy = 0.85
    e.fog_enabled = true
    e.fog_light_color = Color("#83acb1") if chapter == 1 else Color("#aacbde")
    e.fog_density = 0.0030 if chapter == 1 else 0.0019
    e.fog_sky_affect = 0.45
    if chapter==3:
        e.ambient_light_color=Color("#a1c0ee")
        e.ambient_light_energy=.82
        e.fog_light_color=Color("#435775")
        e.fog_density=.009
        e.fog_sky_affect=.25
    if chapter==4:
        e.ambient_light_color=Color("#d3dcf9")
        e.ambient_light_energy=.90
        e.fog_light_color=Color("#a5a9c5")
        e.fog_density=.0027
    if chapter==5:
        e.ambient_light_color=Color("#ffe6ba")
        e.ambient_light_energy=.85
        e.fog_light_color=Color("#dfb77e")
        e.fog_density=.0018
    if chapter==6:
        e.ambient_light_color=Color("#d6e5ff")
        e.fog_light_color=Color("#c7daf1")
        e.fog_density=.0035
    if chapter==7:
        e.ambient_light_color=Color("#c5d6ef")
        e.ambient_light_energy=.93
        e.fog_light_color=Color("#546484")
        e.fog_density=.0031
    env.environment = e
    world.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42,-32,0)
    sun.light_color = Color("#fff1cc")
    sun.light_energy = 1.25
    if chapter==3:
        sun.light_color=Color("#bbd9ff")
        sun.light_energy=.94
        sun.rotation_degrees=Vector3(-37,33,0)
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 55.0
    world.add_child(sun)
    Quality.light_environment(e,sun,chapter)

func color_mat(key: String, c: Color, emissive: float = 0.0) -> StandardMaterial3D:
    if materials.has(key):
        return materials[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 0.87
    if emissive > 0.0:
        m.emission_enabled = true
        m.emission = c
        m.emission_energy_multiplier = emissive
    Quality.detail_material(m,key,emissive)
    materials[key] = m
    return m

func box(p: Vector3, size: Vector3, mat: Material, collision := false, parent: Node3D = null) -> Node3D:
    var holder := StaticBody3D.new() if collision else Node3D.new()
    (parent if parent != null else world).add_child(holder)
    holder.position = p
    var mesh := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size = size
    mesh.mesh = b
    mesh.material_override = mat
    holder.add_child(mesh)
    if collision:
        var c := CollisionShape3D.new()
        var sh := BoxShape3D.new()
        sh.size = size
        c.shape = sh
        holder.add_child(c)
    return holder

func barrier(p: Vector3,size: Vector3) -> void:
    var b := StaticBody3D.new()
    world.add_child(b)
    b.position = p
    var c := CollisionShape3D.new()
    var s := BoxShape3D.new()
    s.size = size
    c.shape = s
    b.add_child(c)

func cylinder(p: Vector3, radius: float, height: float, mat: Material, parent: Node3D = null, top := -1.0) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    var c := CylinderMesh.new()
    c.radial_segments = 8
    c.rings = 1
    c.bottom_radius = radius
    c.top_radius = radius if top < 0 else top
    c.height = height
    m.mesh = c
    m.material_override = mat
    m.position = p
    (parent if parent != null else world).add_child(m)
    return m

func crystal(p: Vector3, size: float, color: Color, parent: Node3D = null) -> void:
    var n := MeshInstance3D.new()
    var m := SphereMesh.new()
    m.radial_segments = 6
    m.rings = 2
    m.radius = size * 0.32
    m.height = size
    n.mesh = m
    n.material_override = color_mat("crystal"+str(color),color,1.3)
    n.position = p + Vector3(0,size/2,0)
    n.rotation.z = rng.randf_range(-0.2,0.2)
    (parent if parent != null else world).add_child(n)

func _terrain(xmax: int, zmax: int, step: int) -> void:
    var mesh := SurfaceTool.new()
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    for x in range(-xmax,xmax,step):
        for z in range(-zmax,zmax,step):
            var points := [Vector2(x,z),Vector2(x+step,z),Vector2(x,z+step),Vector2(x+step,z+step)]
            for j in [0,1,2,1,3,2]:
                var p: Vector2 = points[j]
                var y := height_at(p.x,p.y)
                var n := noise.get_noise_2d(p.x*3.0,p.y*3.0)
                var c: Color
                if chapter == 1:
                    var d := absf(p.x-path_x(p.y))
                    var grass := Color("#315b36").lerp(Color("#658c45"),clampf(0.5+n,0,1))
                    var dirt := Color("#877351").lerp(Color("#b59a6b"),clampf(n+0.5,0,1))
                    c = dirt.lerp(grass,smoothstep(3.8,7.0,d))
                    if absf(p.x)>100.0:
                        c = c.lerp(Color("#52656c"),smoothstep(100.0,143.0,absf(p.x)))
                elif chapter==3:
                    var soil:=Color("#343e49") if p.y>136 or p.y<-160 else (Color("#253b3a") if p.y>-20 else Color("#42444e"))
                    c=soil.lerp(Color("#727886"),.30*clampf(n+.5,0,1))
                    c=c.lerp(Color("#727681"),1.0-smoothstep(3.0,8.0,absf(p.x)))
                elif chapter==4:
                    c=Color("#6f7880").lerp(Color("#b0a7a3"),clampf(n+.5,0,1)*.35)
                elif chapter==6:
                    c=Color("#779d71").lerp(Color("#9ba3b5"),smoothstep(48,100,absf(p.x)))
                    c=c.lerp(Color("#e1dcd0"),1-smoothstep(4,12,absf(p.x)))
                elif chapter==5:
                    c=Color("#c79553").lerp(Color("#eac18a"),clampf(n+.5,0,1)*.7)
                    c=c.lerp(Color("#e4c59c"),.28*(1.0-smoothstep(3.0,11.0,absf(p.x))))
                else:
                    c = Color("#ad9a6a").lerp(Color("#386b4d"),smoothstep(49.0,67.0,absf(p.x)))
                    c = c.lerp(Color("#61727c"),smoothstep(80.0,110.0,absf(p.x)))
                mesh.set_color(c)
                mesh.add_vertex(Vector3(p.x,y,p.y))
    mesh.generate_normals()
    mesh.index()
    var arr := mesh.commit()
    var ground := MeshInstance3D.new()
    ground.mesh = arr
    var shader:=Shader.new()
    shader.code="""shader_type spatial;
varying vec3 wp;
varying vec3 ground_color;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;ground_color=COLOR.rgb;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);}
void fragment(){float grain=n(wp.xz*9.0);float patch=n(wp.xz*.78);float vein=n(wp.xz*3.1);float micro=n(wp.xz*26.0);float tint=.74+.32*patch+.13*grain+.14*vein+.06*micro;ALBEDO=ground_color*tint;ROUGHNESS=.91;NORMAL_MAP=vec3(.5+(n(wp.xz*8.0+vec2(.11,0.0))-grain)*.13,.5+(n(wp.xz*8.0+vec2(0.0,.11))-grain)*.13,1.0);NORMAL_MAP_DEPTH=.28;}
"""
    var mat:=ShaderMaterial.new()
    mat.shader=shader
    ground.material_override=mat
    world.add_child(ground)
    ground.create_trimesh_collision()
    barrier(Vector3(-xmax,8,0),Vector3(1,32,zmax*2.0))
    barrier(Vector3(xmax,8,0),Vector3(1,32,zmax*2.0))
    barrier(Vector3(0,8,-zmax),Vector3(xmax*2.0,32,1))
    barrier(Vector3(0,8,zmax),Vector3(xmax*2.0,32,1))

func _near_reserved(p: Vector3, distance: float = 11.0) -> bool:
    for c in reserved:
        if Vector2(c.x-p.x,c.z-p.z).length()<distance:
            return true
    return false

func _model(path: String,p: Vector3,s: float, yaw: float = 0.0, animated := false) -> Node3D:
    if not ResourceLoader.exists(path):
        return null
    var packed := load(path) as PackedScene
    if packed == null: return null
    var node := packed.instantiate() as Node3D
    world.add_child(node)
    node.position = p
    node.scale = Vector3.ONE*s
    node.rotation.y = yaw
    Models.improve_filtering(node)
    for mesh in node.find_children("*","MeshInstance3D",true,false):
        mesh.visibility_range_end=175.0 if path.contains("Massif") else 105.0
        mesh.visibility_range_end_margin=15.0
    if not animated:
        for ap in node.find_children("*","AnimationPlayer",true,false):
            ap.stop()
            ap.active = false
    else:
        var ap := Models.animation_player(node)
        if ap != null:
            Models.play_preferred(ap,["loop"])
    return node

# Render repeated scenery with MultiMesh grouped by zone, avoiding thousands of nodes.
func _scatter_asset(path: String, transforms: Array[Transform3D], max_range: float=100.0) -> void:
    if transforms.is_empty() or not ResourceLoader.exists(path): return
    var packed := load(path) as PackedScene
    var template := packed.instantiate() as Node3D
    world.add_child(template)
    Models.improve_filtering(template)
    # Spatial buckets allow the engine to cull complete distant groups.
    var buckets := {}
    for tr in transforms:
        var key := Vector2i(floori(tr.origin.x/44.0),floori(tr.origin.z/55.0))
        if not buckets.has(key): buckets[key]=[]
        buckets[key].append(tr)
    for child in template.find_children("*","MeshInstance3D",true,false):
        var m := child as MeshInstance3D
        if m.mesh == null: continue
        var local := template.global_transform.affine_inverse() * m.global_transform
        for key in buckets:
            var batch: Array=buckets[key]
            var origin:=Vector3(key.x*44.0+22.0,0,key.y*55.0+27.5)
            var multi := MultiMesh.new()
            multi.transform_format = MultiMesh.TRANSFORM_3D
            multi.mesh = m.mesh
            multi.instance_count = batch.size()
            for i in batch.size():
                var tr: Transform3D=batch[i]*local
                tr.origin-=origin
                multi.set_instance_transform(i,tr)
            var visual := MultiMeshInstance3D.new()
            visual.multimesh = multi
            visual.material_override = m.material_override
            visual.position=origin
            visual.visibility_range_end=max_range
            visual.visibility_range_end_margin=15.0
            visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if max_range<80 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            world.add_child(visual)
    template.queue_free()

func _forest() -> void:
    _terrain(144,248,4)
    var trees: Array[Transform3D] = []
    var stones: Array[Transform3D] = []
    var grasses: Array[Transform3D] = []
    var shrooms: Array[Transform3D] = []
    for z in range(-231,232,9):
        for x in range(-129,130,10):
            var px := x+rng.randf_range(-3,3)
            var pz := z+rng.randf_range(-3,3)
            var p := place(px,pz)
            if absf(px-path_x(pz))<8.5 or _near_reserved(p,9) or rng.randf()<0.20:
                continue
            var scale_v := rng.randf_range(1.7,3.8)
            var yaw := rng.randf_range(0,TAU)
            trees.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_v),p))
            # Collision with nearby tree trunks; simplified stable cylinder-sized obstacle.
            if absf(px)<118.0:
                barrier(p+Vector3(0,2.1,0),Vector3(scale_v*0.5,4.2,scale_v*0.5))
    # Keep vegetation detailed close to routes, and use instancing.
    for i in range(650):
        var z := rng.randf_range(-235,235)
        var x := path_x(z)+rng.randf_range(-65,65)
        if absf(x-path_x(z))<3.0: continue
        var p := place(x,z)
        var sz := rng.randf_range(0.6,1.5)
        grasses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*sz),p))
        if i%6==0 and not _near_reserved(p,5):
            var stone_size:=rng.randf_range(1.2,3.0)
            stones.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*stone_size),p))
            barrier(p+Vector3(0,stone_size*.22,0),Vector3(stone_size*1.1,stone_size*.55,stone_size*.92))
        if i%11==0:
            shrooms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(0.7,1.6)),p))
    _scatter_asset(FAUNA+"végétation/Saule-LOD.glb",trees,145.0)
    _scatter_asset(FAUNA+"végétation/Herbes-LOD.glb",grasses,50.0)
    _scatter_asset(FAUNA+"environnement/Rochers-moussus.glb",stones,120.0)
    _scatter_asset(FAUNA+"végétation/Champignons-LOD.glb",shrooms,75.0)
    # Distant ridges, ancient stone circles, beacons and distinct clearings.
    for z in [-193,-78,56,180]:
        for side in [-1,1]:
            _model(FAUNA+"environnement/Massif-des-cascades.glb",place(side*130,z),rng.randf_range(5.5,8),rng.randf_range(0,TAU))
    var stone := color_mat("oldstone",Color("#687e77"))
    var gold := color_mat("rune",Color("#85efc4"),1.4)
    for p in reserved:
        if absf(p.z)>215: continue
        for i in range(6):
            var a := i*TAU/6
            var base := place(p.x+cos(a)*5.0,p.z+sin(a)*5.0)
            cylinder(base+Vector3(0,0.85,0),0.38,1.7,stone,null,0.27)
            crystal(base+Vector3(0,1.7,0),0.6,Color("#8aeccf"))
        box(p+Vector3(0,-0.05,0),Vector3(4,0.15,4),stone)
    for z in range(-220,221,24):
        var x := path_x(z)+4.8
        var p := place(x,z)
        cylinder(p+Vector3(0,0.85,0),0.16,1.7,stone)
        var glow_p := p+Vector3(0,1.65,0)
        crystal(glow_p,0.55,Color("#eedd83"))
        if z%48==20:
            _model(FAUNA+"végétation/Herbes-hautes-vent-anime.glb",place(x+1.6,z),1.6,0,true)
    for p in reserved:
        # Nearby high-detail moving vegetation at destinations.
        var off:=p+Vector3(7,0,4)
        off.y=height_at(off.x,off.z)
        _model(FAUNA+"végétation/Saule-des-rives-anime.glb",off,2.1,0,true)
        _model(FAUNA+"végétation/Herbes-hautes-vent-anime.glb",p+Vector3(-3,.06,2),1.25,0,true)
    # Four side-path landmarks (open exploration, no forced corridors).
    for p in [Vector3(-64,0,106),Vector3(65,0,10),Vector3(-72,0,-92),Vector3(48,0,-168)]:
        var y := height_at(p.x,p.z)
        for k in range(3):
            box(Vector3(p.x+k*4-4,y+2.0,p.z),Vector3(1.1,4,1.2),stone,true)
        box(Vector3(p.x,y+4.4,p.z),Vector3(10,0.7,1.6),stone)
        for i in range(3):
            crystal(Vector3(p.x+i*1.1-1.1,y,p.z+3),1.0,Color("#5ae4d7"))

func _river() -> void:
    _terrain(140,320,4)
    # Continuous flowing surface, shader works in Compatibility, no screen texture.
    var water := MeshInstance3D.new()
    water.name="RiviereEternelle"
    var plane := PlaneMesh.new()
    plane.size = Vector2(98,640)
    plane.subdivide_width = 16
    plane.subdivide_depth = 72
    water.mesh = plane
    var shader := Shader.new()
    shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform float test_time=-1.0;
varying vec3 wp;
void vertex(){float t=test_time<0.0?TIME:test_time;wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y+=sin(wp.x*.22+t*1.2)*.08+sin(wp.z*.11-t*1.7)*.09;}
void fragment(){float t=test_time<0.0?TIME:test_time;float w=sin(wp.z*.38-t*2.9+sin(wp.x*.21)*2.1); float v=sin(wp.z*.14-t*1.6+wp.x*.30);float fine=sin(wp.x*1.35+wp.z*.63-t*3.1+sin(wp.z*.27));float f=pow(max(0.0,w),9.0)*.27+pow(max(0.0,v),6.0)*.16+pow(max(0.0,fine),12.0)*.09;float shore=smoothstep(42.0,49.0,abs(wp.x));ALBEDO=mix(mix(vec3(.012,.19,.29),vec3(.10,.51,.60),shore*.62),vec3(.25,.78,.85),f);ROUGHNESS=.20+shore*.19;METALLIC=.04;NORMAL_MAP=vec3(.5+.13*cos(wp.x*1.35+wp.z*.63-t*3.1),.5+.11*cos(wp.z*.38-t*2.9),1.0);NORMAL_MAP_DEPTH=.42;EMISSION=vec3(.012,.06,.085)*f;}
"""
    var sm := ShaderMaterial.new()
    sm.shader = shader
    water.material_override = sm
    water.position.y = 0.15
    world.add_child(water)
    barrier(Vector3(0,-2.8,0),Vector3(100,0.5,640))
    var slab := color_mat("bridge_slab",Color("#8b9b9e"))
    var dark := color_mat("bridge_frame",Color("#364a57"))
    var trim := color_mat("bridge_trim",Color("#bd9d59"))
    var tile_a := color_mat("bridge_tile_a",Color("#758c91"))
    var tile_b := color_mat("bridge_tile_b",Color("#8da2a0"))
    var glow := color_mat("bridge_glow",Color("#4de6f1"),1.3)
    # One single continuous bridge, in the length of the river, from +310 to -310.
    box(Vector3(0,4.6,0),Vector3(12,0.8,620),slab,true)
    # Five connected belvederes widen the same continuous bridge, never an extra crossing.
    var terraces: Array[float]=[-211.0,-95.0,20.0,118.0,224.0]
    var cursor: float=-310.0
    var segments: Array[Vector2]=[]
    for z in terraces:
        segments.append(Vector2(cursor,z-8.0))
        cursor=z+8.0
        box(Vector3(0,4.6,z),Vector3(20,0.8,16),slab,true)
        for side in [-1,1]:
            # Open belvedere rail: full barrier collision, but thin posts and
            # horizontal rails allow the player to see aquatic wildlife below.
            barrier(Vector3(side*9.73,5.65,z),Vector3(.32,1.3,16))
            box(Vector3(side*9.73,6.35,z),Vector3(.55,.14,16),trim)
            box(Vector3(side*9.73,5.35,z),Vector3(.18,.12,16),dark)
            for rail_z in [-7.8,-5.2,-2.6,0.0,2.6,5.2,7.8]:
                box(Vector3(side*9.73,5.65,z+rail_z),Vector3(.27,1.3,.27),dark)
            for dz in [-8.0,8.0]:
                box(Vector3(side*7.82,5.65,z+dz),Vector3(4.0,1.3,.32),dark,true)
                box(Vector3(side*7.82,6.35,z+dz),Vector3(4.0,.18,.65),trim)
            for dz in [-5.0,5.0]:
                crystal(Vector3(side*8.6,5,z+dz),.98,Color("#42e9fb"))
        for k in range(-3,4):
            box(Vector3(k*2.35,5.035,z),Vector3(1.85,.06,2.4),trim if k==0 else tile_a)
    segments.append(Vector2(cursor,310.0))
    for side in [-1,1]:
        for seg in segments:
            var length:=seg.y-seg.x
            var mid:=(seg.x+seg.y)*.5
            box(Vector3(side*5.87,5.65,mid),Vector3(.30,1.3,length),dark,true)
            box(Vector3(side*5.8,6.37,mid),Vector3(.70,.18,length),trim)
        box(Vector3(side*5.2,5.03,0),Vector3(.32,.08,620),trim)
        box(Vector3(side*3.7,5.035,0),Vector3(.08,.07,620),glow)
    # modular slabs / supports; geometric seams, piers and ancient pylons.
    for z in range(-300,301,6):
        box(Vector3(0,5.018,z),Vector3(10.65,0.035,5.86),tile_a if z%12==0 else tile_b)
    for z in range(-300,301,20):
        for side in [-1,1]:
            box(Vector3(side*5.7,5.72,z),Vector3(.85,1.62,.85),slab)
            cylinder(Vector3(side*5.48,6.68,z),.34,.4,trim,null,.24)
            crystal(Vector3(side*5.48,6.89,z),.75,Color("#6cf7ff"))
        if z%40==0:
            for side in [-1,1]:
                cylinder(Vector3(side*3.6,1.5,z),1.0,5.2,dark,null,.68)
                box(Vector3(side*2.7,3.2,z),Vector3(2.6,.65,2.4),slab)
            if z not in [-280,-240,0,240,280]:
                for side in [-1,1]:
                    box(Vector3(side*5,7.0,z),Vector3(0.8,4,1.2),dark)
                box(Vector3(0,9.3,z),Vector3(10.8,.7,1.2),slab)
                crystal(Vector3(0,9.7,z),1.1,Color("#75f1ff"))
    # Shorelines: rocky coves, waterfalls, dense vegetation, snow ridges.
    var trees: Array[Transform3D]=[]
    var stones: Array[Transform3D]=[]
    var reeds: Array[Transform3D]=[]
    var lilies: Array[Transform3D]=[]
    for z in range(-300,301,11):
        for side in [-1,1]:
            for i in range(4):
                var x: float = side*(55.0+i*13+rng.randf_range(-3,3))
                var zz := z+rng.randf_range(-4,4)
                var p := Vector3(x,height_at(x,zz),zz)
                trees.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(1.4,3.1)),p))
            var x: float = side*rng.randf_range(48,55)
            var p := Vector3(x,height_at(x,z),z)
            stones.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(2,5)),p))
            reeds.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*1.8),Vector3(side*47.5,.1,z)))
            lilies.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(1.8,3.8)),Vector3(side*rng.randf_range(10,35),.25,z)))
    _scatter_asset(FAUNA+"végétation/Saule-LOD.glb",trees,145.0)
    _scatter_asset(FAUNA+"environnement/Rochers-moussus.glb",stones,120.0)
    _scatter_asset(FAUNA+"végétation/Roseaux-LOD.glb",reeds,125.0)
    _scatter_asset(FAUNA+"végétation/Nenuphar-LOD.glb",lilies,105.0)
    for z in [-265,-165,-65,38,151,257]:
        for side in [-1,1]:
            _model(FAUNA+"environnement/Massif-des-cascades.glb",Vector3(side*112,4,z),rng.randf_range(5,8),rng.randf_range(0,TAU))
            _model(FAUNA+"environnement/Cascade-eau-animee.glb",Vector3(side*49,0,z),rng.randf_range(2.6,4.4),side*-PI/2,true)
            _model(FAUNA+"végétation/Champignons-lumineux-anime.glb",Vector3(side*24,0,z+12),2.3,0,true)
    # Additional glTF animated water details near the bridge, with the flat tile hidden.
    for z in range(-260,261,64):
        var side := -1 if z%128==0 else 1
        var ripple:=_model(FAUNA+"environnement/Riviere-courant-module-anime.glb",Vector3(side*9,.25,z),2.0,0,true)
        if ripple!=null:
            var surface:=ripple.find_child("Surface eau",true,false) as Node3D
            if surface!=null: surface.hide()
        _model(FAUNA+"végétation/Nenuphar-fleuri-anime.glb",Vector3(side*11,.28,z+8),2.5,0,true)
        _model(FAUNA+"végétation/Roseaux-de-riviere-anime.glb",Vector3(side*46,.22,z),1.6,0,true)
    # Grotto openings (visual cave mouths cut into rocky cliffs).
    for z in [-215,-18,186]:
        var side := -1 if z<0 else 1
        var black := color_mat("cave",Color("#10202a"))
        var p := Vector3(side*51,3.7,z)
        var arch := MeshInstance3D.new()
        var tor := TorusMesh.new()
        tor.inner_radius = 2.8
        tor.outer_radius = 4.0
        tor.rings = 24
        tor.ring_segments = 8
        arch.mesh = tor
        arch.material_override = dark
        arch.rotation.z = PI/2
        arch.position = p
        world.add_child(arch)
        var hole := cylinder(p,2.83,.24,black)
        hole.rotation.z = PI/2
    for z in range(-285,286,30):
        var side := -1 if z%60 == 15 else 1
        _model(FAUNA+"végétation/Champignons-lumineux-anime.glb",Vector3(side*4.6,5,z),1.2,0,true)

func _fauna() -> void:
    # Active fauna around landmarks; decorative animals never count towards rescue.
    var paths := [
        "insectes/Papillon-azur-anime.glb","insectes/Libellule-emeraude-anime.glb",
        "insectes/Luciole-lumineuse-anime.glb","insectes/Scarabee-de-jade-anime.glb",
        "animaux/Grenouille-des-rives-anime.glb","animaux/Poisson-saphir-anime.glb",
        "animaux/Martinet-turquoise-anime.glb","animaux/Lapin-des-berges-anime.glb",
        "animaux/Loutre-brune-anime.glb"]
    for i in range(45 if chapter==1 else 54):
        var kind := i % paths.size()
        var zz := rng.randf_range(-220,220) if chapter==1 else rng.randf_range(-290,290)
        var xx := path_x(zz)+rng.randf_range(-22,22) if chapter==1 else rng.randf_range(-4,4)
        var flying := kind in [0,1,2,6]
        var aquatic := kind in [5,8]
        if chapter==1 and aquatic: continue
        if chapter==2 and aquatic: xx = rng.randf_range(10,36)*(-1 if i%2 else 1)
        var p := place(xx,zz)
        if chapter==2 and aquatic: p.y = .3
        if flying: p.y += rng.randf_range(1.5,3.1) if kind != 6 else rng.randf_range(4,7)
        var scale_v: float = [0.30,0.37,0.25,0.5,0.75,1.2,1.05,0.85,1.1][kind]
        var n := _model(FAUNA+paths[kind],p,scale_v,rng.randf_range(0,TAU),true)
        if n != null:
            ambient.append({"node":n,"center":p,"phase":rng.randf_range(0,TAU),"radius":rng.randf_range(1.3,4.5) if flying or aquatic else 1.6,"rate":rng.randf_range(.15,.43),"flying":flying,"aquatic":aquatic,"ap":Models.animation_player(n)})

func animate_near(player: Vector3,t: float) -> void:
    for a in ambient:
        var n: Node3D = a.node
        var p: Vector3 = a.center
        var active := p.distance_squared_to(player)<70*70
        n.visible = active
        var ap: AnimationPlayer = a.ap
        if ap != null:
            ap.speed_scale = 1.0 if active else 0.0
        if not active: continue
        var phase: float = a.phase+t*a.rate
        var radius: float = a.radius
        n.position.x = p.x+cos(phase)*radius
        n.position.z = p.z+sin(phase)*radius
        if a.flying:
            n.position.y = p.y+sin(phase*2)*.45
        elif a.aquatic:
            n.position.y = p.y+sin(phase*2)*.08
        else:
            n.position.y = height_at(n.position.x,n.position.z) if chapter==1 else 5.0
            if chapter==2: n.position.x = clampf(n.position.x,-4.8,4.8)
        n.rotation.y = -phase



