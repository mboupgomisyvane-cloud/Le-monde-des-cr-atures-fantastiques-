extends Node3D
## The same clearing at dusk and at dawn, with a different direction of travel.
## Geometry is instanced by material, not one draw call per blade or tree.
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Gate=preload("res://scripts/portal.gd")
var atmosphere:=Environment.new()
var people:=Node3D.new()
var john:Node3D
var pets:Array[Node3D]=[]
var arch:Node3D
var lights:Array[Node3D]=[]
var wisp:OmniLight3D
var rng:=RandomNumberGenerator.new()
var hero_clip:=""
var last_beat:=-1
var batches:Dictionary={}

func build(ending:bool) -> void:
    rng.seed=82961
    atmosphere.background_mode=Environment.BG_SKY
    atmosphere.sky=Sky.new()
    var sky:=ProceduralSkyMaterial.new()
    sky.sky_top_color=Color("#306792" if ending else "#131c40")
    sky.sky_horizon_color=Color("#ffce88" if ending else "#ff9986")
    sky.sky_curve=.3
    atmosphere.sky.sky_material=sky
    atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    atmosphere.ambient_light_color=Color("#ffe9c9" if ending else "#b1d6fe")
    atmosphere.ambient_light_energy=.46 if ending else .57
    atmosphere.fog_enabled=true
    atmosphere.fog_density=.028
    atmosphere.fog_sky_affect=.22
    atmosphere.fog_light_color=Color("#deb480" if ending else "#4b6786")
    atmosphere.fog_light_energy=.65
    if ending:
        var dawn:=DirectionalLight3D.new()
        dawn.rotation_degrees=Vector3(-25,-118,0)
        dawn.light_energy=.87
        dawn.light_color=Color("#ffd7aa")
        dawn.shadow_enabled=true
        dawn.directional_shadow_max_distance=36
        add_child(dawn)
    else:
        var sun:=DirectionalLight3D.new()
        sun.rotation_degrees=Vector3(-19,-135,0)
        sun.light_energy=1.3
        sun.light_color=Color("#ffd6a2")
        sun.shadow_enabled=true
        sun.directional_shadow_max_distance=36
        add_child(sun)
    _woods()
    arch=Gate.new()
    add_child(arch)
    arch.position=Vector3(0,0,-6)
    arch.set_open(true)
    add_child(people)
    john=Models.attach(people,Models.PLAYER,1.8)
    Wardrobe.apply(john,10 if ending else 1)
    for path in [Models.CAT,"res://assets/rescue/renard.glb"]:
        if not ResourceLoader.exists(path):continue
        var creature:=Models.attach(people,path,.68 if pets.is_empty() else .83)
        if creature!=null:
            pets.append(creature)
            Models.play_preferred(Models.animation_player(creature),["walk","idle"])
    wisp=OmniLight3D.new()
    wisp.light_color=Color("#ffc850")
    wisp.omni_range=3.0
    wisp.light_energy=.28 if ending else .56
    add_child(wisp)
    var dot:=SphereMesh.new()
    dot.radius=.024
    dot.height=.048
    dot.radial_segments=7
    dot.rings=4
    var silk:=StandardMaterial3D.new()
    silk.albedo_color=Color("#ffe0a2")
    silk.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    silk.emission_enabled=true
    silk.emission=Color("#ffb852")
    silk.emission_energy_multiplier=1.45
    for i in 50:
        var n:=MeshInstance3D.new()
        n.mesh=dot
        n.material_override=silk
        n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(n)
        lights.append(n)

func _piece(key:String,at:Vector3,size:Vector3,tint:Color,turn:Vector3=Vector3.ZERO) -> void:
    if not batches.has(key):batches[key]=[]
    batches[key].append([Transform3D(Basis.from_euler(turn)*Basis.from_scale(size),at),tint])

func _woods() -> void:
    var earth:=MeshInstance3D.new()
    var field:=PlaneMesh.new()
    field.size=Vector2(140,140)
    earth.mesh=field
    var sh:=Shader.new()
    sh.code="""shader_type spatial;
varying vec2 point;
float noise21(vec2 a){vec2 i=floor(a),t=fract(a);t=t*t*(3.-2.*t);
vec4 u=fract(sin(dot(i,vec2(13.27,57.23))+vec4(0.,13.27,57.23,70.50))*17341.236);
return mix(mix(u.x,u.y,t.x),mix(u.z,u.w,t.x),t.y);}
void vertex(){point=VERTEX.xz;}
void fragment(){
float low=noise21(point*1.35);
float grain=noise21(point*18.);
float edge=abs(point.x+.32*sin(point.y*.55)+.65*low-.22);
float moss=smoothstep(.87,2.1,edge+grain*.39);
ALBEDO=mix(vec3(.255,.134,.065),vec3(.044,.144,.075),moss)*(.48+grain*.27+low*.54);
ROUGHNESS=.88;
}"""
    var mat:=ShaderMaterial.new()
    mat.shader=sh
    earth.material_override=mat
    add_child(earth)
    for i in 204:
        var a:=rng.randf()*TAU
        var d:=rng.randf_range(6.7,44)
        var p:=Vector3(cos(a)*d,0,sin(a)*d)
        if absf(p.x)<5 and absf(p.z)<13:continue
        var h:=rng.randf_range(5.5,17.0)
        var bark:=Color("#513129").darkened(rng.randf()*.25)
        _piece("bark",p+Vector3.UP*h*.48,Vector3(.040*h,h,.040*h),bark)
        for k in 6:
            var y:=.34+float(k)*.13
            var width:=h*(1.12-y)*.47
            var color:=Color("#0c453c").lerp(Color("#709856"),rng.randf()*.34+y*.12)
            _piece("fir",p+Vector3.UP*h*y,Vector3(width,h*.34,width),color,Vector3(0,k*2.35,0))
            # Overlapping tufts soften the regular outline of the firs.
            if d<21 and k<5:
                for m in 7:
                    var az:=m*TAU/7.+k*1.47
                    var u:=Vector3(cos(az),0,sin(az))
                    var bud:=p+Vector3.UP*h*(y-.03+.016*sin(az*5.))+u*width*.39
                    var len_twig:=h*(.075+.05*(.5+.5*cos(az*11.)))
                    _piece("fir",bud,Vector3(width*.28,len_twig,width*.31),color.lightened(.018+.028*sin(az*8.)),Vector3(sin(az)*.6,0,-cos(az)*.6))
            if k<3:
                for s in 4:
                    var b:=s*PI*.5+float(k)*2.35
                    var q:=p+Vector3(cos(b)*width*.36,h*(y-.055),sin(b)*width*.36)
                    _piece("fir",q,Vector3(width*.54,h*.18,width*.5),color.darkened(.18),Vector3(-sin(b)*.18,b,cos(b)*.16))
    for k in 290:
        var p:=Vector3(rng.randf_range(-16,16),0,rng.randf_range(-19,15))
        if absf(p.x)<2.05:continue
        var s:=rng.randf_range(.06,.68)
        _piece("stone",p,Vector3(s,s*.7,s*1.4),Color("#557264").darkened(rng.randf()*.44),Vector3(rng.randf(),rng.randf(),rng.randf()))
    for i in 1750:
        var p:=Vector3(rng.randf_range(-12,12),0,rng.randf_range(-13,10))
        if absf(p.x+.29*sin(p.z*.55))<rng.randf_range(1.25,2.0):continue
        var h:=rng.randf_range(.11,.47)
        for k in 3:
            _piece("leaf",p+Vector3((k-1)*.063,h*.4,0),Vector3(.078,h,.028),Color("#47663a").lerp(Color("#81bb64"),rng.randf()),Vector3(.16,rng.randf()*TAU,(k-1)*.5))
        if i%5==0:
            _piece("flower",p+Vector3.UP*h*.96,Vector3(.075,.12,.075),Color("#ffee93" if i%2 else "#bca4fe"))
    for key in batches:
        var mesh:PrimitiveMesh
        if key in ["bark","fir","leaf"]:
            var cone:=CylinderMesh.new()
            cone.radial_segments=7 if key!="leaf" else 4
            cone.rings=0
            cone.top_radius=.25 if key=="bark" else .003
            cone.bottom_radius=.5
            cone.height=1.0
            mesh=cone
        else:
            var orb:=SphereMesh.new()
            orb.radial_segments=6
            orb.rings=3
            mesh=orb
        var pigment:=StandardMaterial3D.new()
        pigment.vertex_color_use_as_albedo=true
        pigment.roughness=.92
        if key=="flower":pigment.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        if key=="fir" or key=="leaf":
            var leaves:=Shader.new()
            leaves.code="""shader_type spatial;
void vertex(){
    float h=VERTEX.y+.5;
    float n=dot(MODEL_MATRIX[3].xz,vec2(.45,.24))+TIME*.92;
    VERTEX.x+=.057*h*sin(n);
    VERTEX.z+=.039*h*cos(n*.74);
    COLOR.rgb*=.53+.47*h;
}
void fragment(){
    ALBEDO=COLOR.rgb;
    ROUGHNESS=.89;
    SPECULAR=.15;
}"""
            var leafmat:=ShaderMaterial.new()
            leafmat.shader=leaves
            mesh.material=leafmat
        if not mesh.material:mesh.material=pigment
        var mm:=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_colors=true
        mm.mesh=mesh
        mm.instance_count=batches[key].size()
        for i in mm.instance_count:
            mm.set_instance_transform(i,batches[key][i][0])
            mm.set_instance_color(i,batches[key][i][1])
        var forest:=MultiMeshInstance3D.new()
        forest.multimesh=mm
        if key in ["leaf","flower","stone"]:forest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(forest)
    batches.clear()

func act(clip:String,angle:float) -> void:
    john.rotation.y=angle
    if hero_clip==clip:return
    hero_clip=clip
    Models.play_preferred(Models.animation_player(john),[clip,"idle_breath"])

func fireflies(time:float,count:float,magnet:Vector3,spiral:float=0.0) -> void:
    for i in lights.size():
        var node:=lights[i]
        node.visible=float(i)<count
        if not node.visible:continue
        var a:=2.399*i+time*.49
        var r:=1.1+fposmod(i*1.32,4.9)
        var pos:=Vector3(cos(a)*r,.62+sin(a*2.21)*.44+fposmod(i*.24+time*.14,2.8),sin(a)*r-2)
        var twist:=a+time*1.8
        var b:=fposmod(.21*i+time*.24,1.0)*2.6
        node.position=pos.lerp(Vector3(cos(twist)*b,2.95+sin(twist)*b,-5.7+b*.2),spiral)
        node.scale=Vector3.ONE*(.53+.25*sin(2.7*time+i))
    lights[0].position=magnet
    lights[0].scale=Vector3.ONE*(1.26+.19*sin(time*4))
    wisp.position=magnet

func home(cam:Camera3D,beat:int,t:float,time:float) -> void:
    var eye:=Vector3.ZERO
    var aim:=Vector3(0,1.25,0)
    var point:=Vector3(-1.07+sin(time*.8)*.15,1.45+sin(time*2.4)*.1,.34)
    var count:=50.0
    cam.fov=49.0
    people.position=Vector3.ZERO
    match beat:
        0:
            act("walk",0)
            people.position.z=lerpf(-5.3,0,t)
            eye=Vector3(3.2-1.6*t,2.4-t,5.4)
            aim.z=people.position.z
            point.z=aim.z+.88
            count=1
        1:
            act("talk",-.62)
            eye=Vector3(-1.92+t*.61,1.52,2.46)
            aim=Vector3(-.37,1.25,.1)
            count=1
        2:
            act("look_around",-.14)
            point.y=lerpf(1.3,.28,t)
            count=1+49*smoothstep(.32,.89,t)
            eye=Vector3(-3.3+t*4,.44+t*3.2,5.7)
            aim.y=.95
        3:
            act("wave",.43)
            eye=Vector3(1.7-t,1.8,2.92+t)
        4:
            act("walk",0)
            people.position.z=t*4.8
            eye=Vector3(-4.3+2*t,2.6+7.5*t,8+4.8*t)
            aim=Vector3(0,2.1,1.2)
            cam.fov=52+9*t
    for i in pets.size():
        pets[i].position=Vector3((-1.12 if i==0 else 1.12)*(1.0+t*2 if beat==4 else 1.0),0,.41)
        pets[i].rotation.y=(-.62 if i==0 else .62) if beat==4 else 0.0
        if beat!=last_beat:Models.play_preferred(Models.animation_player(pets[i]),["walk","run"] if beat in [0,4] else ["idle","repos"])
    last_beat=beat
    fireflies(time,count,point)
    cam.global_position=to_global(eye)
    cam.look_at(to_global(aim))
