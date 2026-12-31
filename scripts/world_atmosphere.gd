extends Node3D
## The scene owns all batches and materials. Shared meshes never inherit a
## previous map's position. No extra saved game state.
const WALK=preload("res://shaders/procession.gdshader")
const CANDY=preload("res://shaders/candy_ground.gdshader")
var actor:Node3D
var linked:Array[ShaderMaterial]=[]
var rng:=RandomNumberGenerator.new()
var observer:=Vector3.INF
var motes:MultiMeshInstance3D
var brushes:Array[Node3D]=[]
var belts:Array[Node3D]=[]

func install(world:Node3D,hero:Node3D,ch:int,relief:Texture2D) -> void:
    actor=hero
    rng.seed=8133+ch
    _air(ch)
    if ch==8:
        _kingdom(world)
        _festoon(false)
    if ch==9:
        _workshop(world,relief)
        _festoon(true)
    if ch==6: _courts()
    set_process(hero!=null)
    if hero!=null:track(hero.global_position)

func track(p:Vector3) -> void:
    if p.distance_squared_to(observer)<.00025:return
    observer=p
    motes.position=p
    for m in linked: m.set_shader_parameter("walker",p)

func _process(delta:float) -> void:
    if not is_instance_valid(actor): return
    track(actor.global_position)
    for flower in brushes:
        var d:=flower.global_position-observer
        if d.length_squared()>6.25 and flower.rotation.length_squared()<.00001:continue
        var strength:=(1.-smoothstep(.15,1.42,d.length()))*.63
        d=d.normalized()
        flower.rotation=flower.rotation.lerp(Vector3(d.z,0,-d.x)*strength,1.-exp(-delta*9.))
    for wheel in belts:
        var distance:=observer.distance_to(wheel.global_position)
        var speed:=.32+1.35*(1.-smoothstep(3.,10.,distance))
        wheel.rotation.z+=delta*speed*signf(wheel.position.x)

func _surface(code:String)->ShaderMaterial:
    var s:=Shader.new()
    s.code="shader_type spatial;\n"+code
    var m:=ShaderMaterial.new()
    m.shader=s
    return m

func _batch(mesh:Mesh,mat:Material,transforms:Array,colors:Array,title:String)->MultiMeshInstance3D:
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_colors=true
    mm.mesh=mesh
    mm.instance_count=transforms.size()
    for i in range(mm.instance_count):
        mm.set_instance_transform(i,transforms[i])
        mm.set_instance_color(i,colors[i%colors.size()])
    var batch:=MultiMeshInstance3D.new()
    batch.name=title
    batch.multimesh=mm
    batch.material_override=mat
    batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(batch)
    return batch

func _orb()->SphereMesh:
    var mesh:=SphereMesh.new()
    mesh.radial_segments=10
    mesh.rings=5
    return mesh

func _air(ch:int) -> void:
    # The grid follows the player but wraps on fixed world coordinates, so the
    # moving particles do not follow the camera. One draw call for every biome.
    var dust:=_surface("""
render_mode unshaded,cull_disabled;
uniform vec3 walker=vec3(0.);
uniform float fall=.25;
uniform float wind=.5;
void vertex(){
    vec3 seed=MODEL_MATRIX[3].xyz-walker;
    float phase=seed.x*.81+seed.z*1.41;
    vec3 drift=vec3(TIME*wind+sin(phase+TIME),-TIME*fall+.44*sin(phase+TIME*.75),sin(phase+TIME*.31)*1.3);
    vec3 d=mod(seed+drift+vec3(12.,0.,12.)-walker,vec3(24.,7.,24.))-vec3(12.,0.,12.);
    d.y=mod(d.y+walker.y,7.);
    float contact=1.-smoothstep(.25,2.1,length(d));
    d+=vec3(cos(phase)*.36,.74,sin(phase)*.36)*contact;
    float shrink=(1.-smoothstep(8.7,11.9,length(d.xz)))*smoothstep(.0,.63,d.y)*(1.-smoothstep(6.4,7.,d.y));
    float unit=max(.0001,length(MODEL_MATRIX[0].xyz));
    float pulse=.81+.19*sin(phase+TIME*2.7);
    vec3 card=INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y;
    VERTEX=(d-seed)/unit+card*pulse*shrink;
}
void fragment(){
    vec2 uv=UV*2.-1.;
    if(abs(uv.x)+abs(uv.y)>.96){discard;}
    ALBEDO=COLOR.rgb;
}
""")
    var shades:=["#ffe885","#a1f2ff","#71fada","#ffc999","#eab479","#fed769","#9fc8ff","#fff2b0","#ffd080","#8bffff"]
    dust.set_shader_parameter("fall",[.34,-.13,-.31,.1,.18,-.34,.08,.56,-.27,-.63][ch-1])
    dust.set_shader_parameter("wind",1.94 if ch==5 else .41)
    linked.append(dust)
    var tr:=[]
    for i in range(120 if ch in [3,6,8,10] else 58):
        var size:=rng.randf_range(.017,.077) if ch in [3,6,8,10] else rng.randf_range(.014,.046)
        tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),Vector3(rng.randf_range(-12,12),rng.randf_range(0,7),rng.randf_range(-12,12))))
    motes=_batch(QuadMesh.new(),dust,tr,[Color(shades[ch-1]),Color("#f8f2d8")],"Poussières")
    motes.custom_aabb=AABB(Vector3(-14,-1,-14),Vector3(28,10,28))

func _kingdom(world:Node3D)->void:
    var ribbon:=ShaderMaterial.new()
    ribbon.shader=CANDY
    ribbon.set_shader_parameter("base_color",Color("#f5cb91"))
    linked.append(ribbon)
    for n in world.get_children():
        if not n is Node3D or n==self: continue
        for mesh in n.get_children():
            if mesh is MeshInstance3D and mesh.mesh is BoxMesh:
                if mesh.material_override is ShaderMaterial and mesh.material_override.shader==CANDY:
                    linked.append(mesh.material_override)
                elif mesh.mesh.size.y<.10 and mesh.mesh.size.x>10.:
                    mesh.material_override=ribbon
            if mesh is Node3D and "Fleurs" in str(mesh.get_meta("source_glb","")):
                if n.position.distance_to(Vector3(9,0,-52))<2.5:
                    n.position.x+=3.1
                brushes.append(n)
    _hills()
    _sprinkles()
    _fountains([Vector3(0,2.52,26),Vector3(-18,2.14,60),Vector3(18,2.14,60)],true)

func _hills()->void:
    var high:=SphereMesh.new()
    high.radial_segments=26
    high.rings=13
    var hills:=_surface("""
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
    float sugar=.30+.045*sin(local.x*16.+local.z*7.)+.035*cos(local.z*18.);
    float cap=smoothstep(sugar,sugar+.013,local.y);
    ALBEDO=mix(COLOR.rgb,vec3(.99,.78,.85),cap);
    ROUGHNESS=.74;
}
""")
    var tr:=[]
    for i in range(36):
        var a:=TAU*i/36.
        var radius:=rng.randf_range(28,49)
        var height:=rng.randf_range(18,46)
        tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(radius,height,radius)),Vector3(sin(a)*99,-3,cos(a)*135)))
    var colors:=[Color("#a25d95"),Color("#43acac"),Color("#cc688a"),Color("#8b85bc")]
    _batch(high,hills,tr,colors,"Vallons de sucre glace")

func _sprinkles()->void:
    # Tiny sweets bounce away from feet then settle in place, without a body per sweet.
    var tr:=[]
    for i in range(116):
        var x:=(-1. if i%2==0 else 1.)*rng.randf_range(5.5,19.5)
        var z:=rng.randf_range(-44,65)
        if absf(z-12.)<2.4 or absf(z-45.)<2.4 or absf(z+18.)<2.4 or absf(z+38.)<2.4: continue
        var radius:=rng.randf_range(.18,.65)
        for j in range(6):
            var p:=Vector3(x+rng.randf_range(-1.,1.),-.043,z+rng.randf_range(-1.,1.))
            var size:=radius*rng.randf_range(.39,1.)
            tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(size,size*.72,size)),p))
    var m:=_surface("""
uniform vec3 walker;
void vertex(){
    vec3 d=MODEL_MATRIX[3].xyz-walker;
    float touch=1.-smoothstep(.25,1.57,length(d));
    float spring=.7+.3*sin(7.*TIME+MODEL_MATRIX[3].x*9.);
    VERTEX.y+=touch*(1.+spring);
    VERTEX.xz+=normalize(d.xz+vec2(.01))*touch*.78;
}
void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=.48;SPECULAR=.43;}
""")
    linked.append(m)
    _batch(_orb(),m,tr,[Color("#ec697f"),Color("#ffbc60"),Color("#b1467f"),Color("#4fbab1"),Color("#e7bdc8")],"Dragées")

func _festoon(factory:bool)->void:
    var strips:=[]
    var bulbs:=[]
    var y:=12.5 if factory else 5.2
    var span:=34. if factory else 12.
    var count:=52 if factory else 24
    var cord:=BoxMesh.new()
    var matte:=StandardMaterial3D.new()
    matte.albedo_color=Color("#354d3d") if factory else Color("#945579")
    var rows:=[62.,42.,22.,2.,-18.,-38.,-58.] if factory else [58.,41.,24.,7.,-10.,-27.]
    for z in rows:
        var prev:=Vector3(-span,y,z)
        for i in range(1,count+1):
            var t:=float(i)/count
            var point:=Vector3(span*(2.*t-1.),y-sin(PI*t)*(3.1 if factory else 1.24),z)
            var d:=point-prev
            var b:=Basis(Vector3.FORWARD,-atan2(d.y,d.x))*Basis.IDENTITY.scaled(Vector3(d.length()+.01,.058,.058))
            strips.append(Transform3D(b,(prev+point)*.5))
            bulbs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.245,.34,.245)),point-Vector3.UP*.15))
            prev=point
    _batch(cord,matte,strips,[Color.WHITE],"Guirlandes")
    var mat:=_surface("""
varying float energy;
uniform vec3 walker;
void vertex(){
    vec3 wp=MODEL_MATRIX[3].xyz;
    float focus=1.-smoothstep(2.,11.,length(wp.xz-walker.xz));
    energy=.49+.18*sin(2.5*TIME+wp.x*.81+wp.z)+.49*focus;
    VERTEX.x+=sin(2.4*TIME+.48*wp.z+wp.x*.16)*(.5-VERTEX.y)*.17;
}
void fragment(){ALBEDO=COLOR.rgb;EMISSION=COLOR.rgb*energy;ROUGHNESS=.4;}
""")
    linked.append(mat)
    _batch(_orb(),mat,bulbs,[Color("#ef6153"),Color("#ffd469"),Color("#64c899"),Color("#ffb082"),Color("#85d0fe")],"Lanternes")

func _workshop(world:Node3D,relief:Texture2D)->void:
    var wood:=ShaderMaterial.new()
    wood.shader=WALK
    wood.set_shader_parameter("details",relief)
    wood.set_shader_parameter("timber",true)
    var panel:=StandardMaterial3D.new()
    panel.albedo_color=Color("#f6cb90")
    panel.emission_enabled=true
    panel.emission=Color("#ffd68d")
    panel.emission_energy_multiplier=.56
    for n in world.get_children():
        if n is OmniLight3D:
            n.omni_range=19.
            n.light_energy=1.56
            n.distance_fade_enabled=true
            n.distance_fade_begin=27.
            n.distance_fade_length=11.
            continue
        if n is StaticBody3D or (n is Node3D and is_equal_approx(n.position.y,12.7)):
            for mesh in n.get_children():
                if mesh is MeshInstance3D and mesh.mesh is BoxMesh:
                    if mesh.mesh.size.x>70. and n.position.y<0.:mesh.material_override=wood
                    elif is_equal_approx(n.position.y,12.7):mesh.material_override=panel
    _joinery(panel)
    var brass:=StandardMaterial3D.new()
    brass.albedo_color=Color("#f8b13f")
    brass.metallic=.23
    brass.roughness=.47
    var rim:=TorusMesh.new()
    rim.outer_radius=1.49
    rim.inner_radius=1.06
    rim.rings=32
    rim.ring_segments=8
    for x in [-27.,27.]:
        for z in [-42.,-52.]:
            var bearing:=Node3D.new()
            add_child(bearing)
            bearing.position=Vector3(x,3.8,z+2.71)
            belts.append(bearing)
            var ring:=MeshInstance3D.new()
            ring.mesh=rim
            ring.material_override=brass
            ring.rotation.x=PI*.5
            bearing.add_child(ring)
            var tr:=[]
            for j in range(12):
                var b:=Basis(Vector3.BACK,TAU*j/12.)
                tr.append(Transform3D(b*Basis.IDENTITY.scaled(Vector3(.30,.39,.27)),b.y*1.56))
                if j<3:tr.append(Transform3D(b*Basis.IDENTITY.scaled(Vector3(.17,2.52,.23)),Vector3.ZERO))
            var teeth:=_batch(BoxMesh.new(),brass,tr,[Color.WHITE],"Pignons")
            teeth.reparent(bearing,false)

func _joinery(panel:Material)->void:
    # Painted mouldings, brass panels and inset lights on the factory walls.
    var wood:=StandardMaterial3D.new()
    wood.vertex_color_use_as_albedo=true
    wood.roughness=.68
    var rails:=[]
    var colors:=[]
    var panes:=[]
    for z in [-74.24,74.24]:
        for x in range(-32,33,8):
            panes.append(Transform3D(Basis.from_scale(Vector3(5.2,4.8,.14)),Vector3(x,7.,z)))
            for dx in [-2.84,0.,2.84]:
                rails.append(Transform3D(Basis.from_scale(Vector3(.29,6.,.32)),Vector3(x+dx,7.,z)))
                colors.append(Color("#3a5151"))
            for h in [4.43,7.,9.57]:
                rails.append(Transform3D(Basis.from_scale(Vector3(6.,.26,.34)),Vector3(x,h,z)))
                colors.append(Color("#a07742"))
    for z in [-35.,0.,38.]:
        for side in [-1,1]:
            for face in [-1,1]:
                for j in range(6):
                    var x:float=side*(16.45+3.34*j)
                    for dx in [-1.57,1.57]:
                        rails.append(Transform3D(Basis.from_scale(Vector3(.13,7.36,.15)),Vector3(x+dx,3.7,z+.37*face)))
                        colors.append(Color("#b58c52"))
                    for h in [.42,3.2,7.3]:
                        rails.append(Transform3D(Basis.from_scale(Vector3(3.21,.13,.16)),Vector3(x,h,z+.39*face)))
                        colors.append(Color("#b58c52"))
                    panes.append(Transform3D(Basis.from_scale(Vector3(2.84,1.99,.09)),Vector3(x,5.62,z+.37*face)))
                    for h in [4.52,5.6,6.7]:
                        rails.append(Transform3D(Basis.from_scale(Vector3(2.93,.11,.14)),Vector3(x,h,z+.45*face)))
                        colors.append(Color("#704531"))
                    rails.append(Transform3D(Basis.from_scale(Vector3(.11,2.23,.13)),Vector3(x,5.62,z+.45*face)))
                    colors.append(Color("#704531"))
    _batch(BoxMesh.new(),wood,rails,colors,"Boiseries")
    var windows:=panel.duplicate() as StandardMaterial3D
    windows.albedo_color=Color("#d59765")
    windows.emission=Color("#ffac5c")
    windows.emission_energy_multiplier=.42
    _batch(BoxMesh.new(),windows,panes,[Color.WHITE],"Verrières")

func _courts()->void:
    # Tall cypresses establish scale along the outer edges of the five terraces.
    var foliage:=_surface("""
uniform vec3 walker;
void vertex(){
    vec3 p=MODEL_MATRIX[3].xyz;
    float top=smoothstep(-.5,.5,VERTEX.y);
    VERTEX.x+=.094*sin(TIME*1.13+p.z)*top*top;
    VERTEX.xz*=1.24-.57*top;
}
void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=.96;}
""")
    var tr:=[]
    var bases:=[]
    var body:=StaticBody3D.new()
    add_child(body)
    body.name="Troncs des cyprès"
    var shape:=CylinderShape3D.new()
    shape.height=2.2
    shape.radius=.17
    for row in [[110.,0.],[65.,5.],[20.,11.],[-28.,17.],[-78.,23.],[-126.,30.]]:
        for side in [-1,1]:
            for i in range(5):
                var z:float=row[0]+i*3.1-6.2
                var x:float=side*(31.+float(i%2)*2.4)
                var h:=rng.randf_range(4.3,7.2)
                tr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.7,h,1.65)),Vector3(x,row[1]+h*.5+.7,z)))
                var collision:=CollisionShape3D.new()
                collision.shape=shape
                collision.position=Vector3(x,row[1]+1.1,z)
                body.add_child(collision)
                bases.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.29,1.3,.29)),Vector3(x,row[1]+.65,z)))
    var trunk:=StandardMaterial3D.new()
    trunk.albedo_color=Color("#624532")
    var trees:=_batch(_orb(),foliage,tr,[Color("#265947"),Color("#48713b"),Color("#235242"),Color("#718649")],"Cyprès")
    trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    _batch(BoxMesh.new(),trunk,bases,[Color.WHITE],"Troncs")

    _fountains([Vector3(40,2.72,115),Vector3(-40,7.72,70),Vector3(40,13.72,25),Vector3(-40,19.72,-23),Vector3(40,25.72,-73)],false)

func _fountains(sources:Array,candy:bool)->void:
    # Each stream follows a ballistic arc. The jet rises as the player
    # approaches the basin. One draw call for every fountain in the world.
    var drops:=_surface("""
uniform vec3 walker;
uniform float height=1.99;
void vertex(){
    vec3 anchor=MODEL_MATRIX[3].xyz;
    float near_jet=1.-smoothstep(2.5,9.,distance(walker,anchor));
    float t=fract(TIME*1.03+float(INSTANCE_ID)*.051);
    float v=.58+near_jet*.77;
    VERTEX.x+=(.45+1.91*t)/.072;
    VERTEX.y+=(v*4.*t*(1.-t)-height*t*t)/.072;
}
void fragment(){ALBEDO=COLOR.rgb;EMISSION=COLOR.rgb*.22;ROUGHNESS=.21;}
""")
    drops.set_shader_parameter("height",1.77 if candy else 2.08)
    linked.append(drops)
    var tr:=[]
    for p in sources:
        for i in range(8):
            var b:=Basis(Vector3.UP,TAU*i/8.).scaled(Vector3.ONE*.072)
            for k in range(19): tr.append(Transform3D(b,p))
    var colors:=[Color("#f4b65a"),Color("#fce5b3")] if candy else [Color("#59b3d2"),Color("#c3f6fe")]
    var drop:=SphereMesh.new()
    drop.radial_segments=5
    drop.rings=2
    var jets:=_batch(drop,drops,tr,colors,"Jets")
    jets.extra_cull_margin=4.
