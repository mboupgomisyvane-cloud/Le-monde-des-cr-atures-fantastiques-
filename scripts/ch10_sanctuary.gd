extends Node3D
## Le Sanctuaire. Les géodes, arcs et champs de cristaux sont regroupés par
## matériau dans des MultiMesh. Seuls les fragments et l'astrolabe tournent.
const SKY=preload("res://shaders/ch10_sky.gdshader")
const STONE=preload("res://shaders/ch10_stone.gdshader")
const PRISM=preload("res://shaders/ch10_prism.gdshader")
const COLORS=["#6f94eb","#77e5e3","#b79efa","#59aee8","#659ce4"]
var rng:=RandomNumberGenerator.new()
var env:=Environment.new()
var sky_mat:=ShaderMaterial.new()
var floor_mat:=ShaderMaterial.new()
var sun:=DirectionalLight3D.new()
var stone:=StandardMaterial3D.new()
var gold:=StandardMaterial3D.new()
var lit:=StandardMaterial3D.new()
var gem:=ArrayMesh.new()
var shards:Array[Transform3D]=[]
var tints:Array[Color]=[]
var batches:Dictionary={}
var clock:=0.
var armillary:Node3D
var satellites:Array[Node3D]=[]
var tokens:Array[Node3D]=[]
var pulse:MeshInstance3D
var dawn:=0.0

func _ready():
    rng.seed=170519
    _light()
    _ground()
    _architecture()
    _mountains()
    _finish_batches()
    _star()
    _make_wave()

func _light():
    var sky:=Sky.new()
    sky_mat.shader=SKY
    sky.sky_material=sky_mat
    sky.radiance_size=Sky.RADIANCE_SIZE_64
    sky.process_mode=Sky.PROCESS_MODE_REALTIME
    env.background_mode=Environment.BG_SKY
    env.sky=sky
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#bac9f6")
    env.ambient_light_energy=.64
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    env.fog_enabled=true
    env.fog_light_color=Color("#716eaa")
    env.fog_density=.009
    env.fog_sky_affect=.025
    env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure=1.04
    var e:=WorldEnvironment.new()
    e.environment=env
    add_child(e)
    sun.light_color=Color("#ffeaca")
    sun.light_energy=1.36
    sun.shadow_enabled=true
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance=52
    sun.rotation_degrees=Vector3(-44,-36,0)
    add_child(sun)
    var rim:=DirectionalLight3D.new()
    rim.light_color=Color("#a3e6ff")
    rim.light_energy=.45
    rim.rotation_degrees=Vector3(-26,132,0)
    add_child(rim)

func _ground():
    var m:=MeshInstance3D.new()
    var plane:=PlaneMesh.new()
    plane.size=Vector2(165,242)
    m.mesh=plane
    floor_mat.shader=STONE
    m.material_override=floor_mat
    add_child(m)
    _collision(Vector3(0,-.55,0),Vector3(76,1.1,152))
    for sign_x in [-1,1]:
        _collision(Vector3(sign_x*36,5,0),Vector3(1,10,153))
        _collision(Vector3(0,5,sign_x*75),Vector3(74,10,1))

func _collision(center:Vector3,size:Vector3):
    var shape:=BoxShape3D.new()
    shape.size=size
    var c:=CollisionShape3D.new()
    c.shape=shape
    var b:=StaticBody3D.new()
    b.add_child(c)
    add_child(b)
    b.position=center

func _architecture():
    stone.albedo_color=Color("#344674")
    stone.roughness=.54
    gold.albedo_color=Color("#ffd58b")
    gold.metallic=.59
    gold.roughness=.26
    lit.albedo_color=Color("#79d6ea")
    lit.emission_enabled=true
    lit.emission=Color("#66bad6")
    lit.emission_energy_multiplier=.85
    for z in [46,19,-7,-31]:
        # A series of open vaulted doorways over the path.
        for side in [-1,1]:
            var p:=Vector3(side*6.,0,z)
            _pillar(p,5.9)
            _bouquet(p+Vector3(side*.85,0,0),1.85)
        for i in range(19):
            var a:float=(float(i)+.5)*PI/19.
            var rot:=Basis(Vector3.BACK,a)
            var p:=Vector3(6*cos(a),5.87+6*sin(a),z)
            _block(p,Vector3(.84,.98,.91),stone,rot)
            _block(p+rot.x*.29,Vector3(.12,.99,1.01),gold,rot)
            _block(p-rot.x*.34,Vector3(.10,.96,.96),lit,rot)
        _shard(Vector3(0,10.7,z+.12),.58,2.95,0.,0.,Color("#92f7ed"))
    for i in range(12):
        var a:=TAU*i/12.0
        if i%6==0:continue
        var p:=Vector3(17*sin(a),0,-49+17*cos(a))
        var h:=6.0-3.1*cos(a)
        _pillar(p,h)
        _shard(p+Vector3.UP*h,.9,4.0,0.,a,Color("#c79dff"))
    for z in range(-60,66,8):
        if z<-34:continue
        for sign_x in [-1,1]:
            var p:=Vector3(sign_x*4.22,0,z)
            _block(p+Vector3.UP*.18,Vector3(.62,.36,.62),stone)
            _block(p+Vector3.UP*.36,Vector3(.55,.055,.55),gold)
            _shard(p+Vector3.UP*.32,.23,.78,0.,.43,Color("#ffe6a4"))
            _collision(p+Vector3.UP*.45,Vector3(.53,.9,.53))
    for p in [Vector3(-23,0,33),Vector3(22,0,29),Vector3(-20,0,-12),Vector3(23,0,-24),Vector3(-16,0,58),Vector3(14,0,53)]:
        _bouquet(p,5.7)
        _collision(p+Vector3.UP*2,Vector3(3.2,4,3.2))
    for i in range(110):
        var a:=rng.randf_range(-32.8,32.8)
        if absf(a)<6.5:continue
        _bouquet(Vector3(a,0,rng.randf_range(-32.,62.)),rng.randf_range(.12,.48))

func _pillar(base:Vector3,h:float):
    _block(base+Vector3.UP*h*.5,Vector3(1.11,h,1.11),stone)
    for y in [.31,.68,h-.66,h-.34]:
        _block(base+Vector3.UP*y,Vector3(1.42,.19,1.42),gold)
    _block(base+Vector3.UP*h*.5,Vector3(.175,h-.9,1.13),lit)
    _collision(base+Vector3.UP*h*.5,Vector3(1.31,h,1.31))

func _block(p:Vector3,size:Vector3,mat:Material,rot:=Basis.IDENTITY):
    if not batches.has(mat):batches[mat]=[]
    batches[mat].append(Transform3D(rot*Basis.from_scale(size),p))

func _bouquet(p:Vector3,h:float):
    var color:=Color(COLORS[rng.randi_range(0,4)])
    _shard(p,h*.18,h,.12,rng.randf()*TAU,color)
    for j in range(5):
        var a:=TAU*j/5.+.14
        _shard(p+Vector3(cos(a),0,sin(a))*h*.135,h*rng.randf_range(.071,.13),h*rng.randf_range(.28,.81),rng.randf_range(.21,.62),-a,color.lightened(.13))

func _mountains():
    for side in [-1,1]:
        for i in range(54):
            var p:=Vector3(side*rng.randf_range(38.,50.),-.2,rng.randf_range(-87.,87.))
            _bouquet(p,rng.randf_range(6.,24.))
        for i in range(26):
            var p:=Vector3(rng.randf_range(-45.,45.),-.2,side*rng.randf_range(79.,91.))
            _bouquet(p,rng.randf_range(4.,21.))
        for i in range(25):
            var p:=Vector3(side*35.9,0,-73.+i*6.)
            _bouquet(p,rng.randf_range(2.,6.))

func _shard(base:Vector3,width:float,height:float,tilt:float,angle:float,tint:Color):
    var basis:=Basis(Vector3.UP,angle)*Basis(Vector3.BACK,-tilt)*Basis.from_scale(Vector3(width,height,width))
    shards.append(Transform3D(basis,base))
    tints.append(tint)

func _face(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,f:float):
    var normal:=(b-a).cross(c-a).normalized()
    for v in [a,b,c]:
        st.set_normal(normal)
        st.set_uv(Vector2(f,v.y))
        st.add_vertex(v)

func _finish_batches():
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for j in range(6):
        var a:=TAU*j/6.
        var b:=a+TAU/6.
        var p:=Vector3(cos(a),0,sin(a))
        var q:=Vector3(cos(b),0,sin(b))
        var u:=p*.79+Vector3.UP*.75
        var v:=q*.79+Vector3.UP*.75
        _face(st,p,u,q,a)
        _face(st,q,u,v,a)
        _face(st,u,Vector3(.16,1,.05),v,a+.3)
        _face(st,p,q,Vector3.ZERO,a)
    gem=st.commit()
    var prism_mat:=ShaderMaterial.new()
    prism_mat.shader=PRISM
    gem.surface_set_material(0,prism_mat)
    _batch(gem,shards,tints)
    for mat in batches:
        var cube:=BoxMesh.new()
        cube.material=mat
        _batch(cube,batches[mat],[])
    batches.clear()
    shards.clear()
    tints.clear()

func _batch(mesh:Mesh,transforms:Array,colors:Array):
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_colors=not colors.is_empty()
    mm.mesh=mesh
    mm.instance_count=transforms.size()
    for i in range(transforms.size()):
        mm.set_instance_transform(i,transforms[i])
        if mm.use_colors:mm.set_instance_color(i,colors[i])
    var holder:=MultiMeshInstance3D.new()
    holder.multimesh=mm
    if mm.use_colors:holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(holder)

func _star():
    armillary=Node3D.new()
    add_child(armillary)
    armillary.position=Vector3(0,12,-65)
    for i in range(3):
        var radius:=2.8+.77*i
        var ring:=_circle(armillary,radius,.14 if i!=1 else .05,gold if i!=1 else lit)
        ring.rotation=Vector3(PI*.30*(1+i),.6*i,0)
        satellites.append(ring)
    _jewel(armillary,1.53,4.55)
    for i in range(10):
        var a:=TAU*i/10.
        var star:=Node3D.new()
        armillary.add_child(star)
        star.position=Vector3(cos(a),sin(a),0)*5.45
        star.rotation.z=a-PI*.5
        _jewel(star,.30,1.16)

func _jewel(parent:Node3D,width:float,height:float):
    for side in [-1,1]:
        var shard:=MeshInstance3D.new()
        shard.mesh=gem
        shard.scale=Vector3(width,height*.5,width)
        if side==-1:shard.rotation.x=PI
        parent.add_child(shard)

func _circle(parent:Node3D,radius:float,width:float,mat:Material)->MeshInstance3D:
    var mesh:=TorusMesh.new()
    mesh.inner_radius=radius-width
    mesh.outer_radius=radius+width
    mesh.rings=48
    mesh.ring_segments=8
    var ring:=MeshInstance3D.new()
    ring.mesh=mesh
    ring.material_override=mat
    parent.add_child(ring)
    return ring

func collectible(p:Vector3)->Node3D:
    var token:=Node3D.new()
    add_child(token)
    token.position=p
    _jewel(token,.30,1.19)
    _circle(token,.54,.035,gold).rotation.x=.64
    _circle(token,.45,.022,lit).rotation.z=-.66
    tokens.append(token)
    var lamp:=OmniLight3D.new()
    lamp.light_color=Color("#89f9ff")
    lamp.light_energy=1.4
    lamp.omni_range=3.7
    token.add_child(lamp)
    return token

func _make_wave():
    pulse=_circle(self,1.,.026,lit)
    pulse.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    pulse.hide()

func release(pos:Vector3):
    pulse.position=Vector3(pos.x,.115,pos.z)
    pulse.scale=Vector3.ONE*.2
    pulse.show()
    var t:=create_tween()
    t.tween_property(pulse,"scale",Vector3(8.,1.,8.),.86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    t.tween_callback(pulse.hide)

func sunrise(strength:float,instant:=false):
    if instant:_light_change(strength)
    else:create_tween().tween_method(_light_change,dawn,strength,3.1).set_trans(Tween.TRANS_SINE)

func _light_change(value:float):
    dawn=value
    sky_mat.set_shader_parameter("dawn",value)
    floor_mat.set_shader_parameter("dawn",value)
    sun.light_color=Color("#ffeaca").lerp(Color("#ffd0a2"),value)
    env.fog_light_color=Color("#716eaa").lerp(Color("#cda7a0"),value)

func _process(delta:float):
    clock+=delta
    armillary.rotation.z=clock*.067
    armillary.position.y=12.+.46*sin(clock*.5)
    for i in range(satellites.size()):
        satellites[i].rotation.y=clock*(.21+.08*i)+.6*i
    for i in range(tokens.size()):
        tokens[i].rotation.y=clock*1.52
        tokens[i].position.y=1.01+.14*sin(clock*2.+i)
