extends Node3D
## A sunny rural epilogue: forest clearing, unique maze, fenced working farm.
const Words=preload("res://scripts/bonus_text.gd")
const Maze=preload("res://scripts/bonus_maze.gd")
const Models=preload("res://scripts/model_assets.gd")
const ANIMALS=[
    ["cow","Vache",1.65,Vector3(-19,0,-58),Vector2(7,5),.64],
    ["duck","Canard",.50,Vector3(19,0,-55),Vector2(2.8,2.1),.64],
    ["pig","Cochon",.92,Vector3(-6,0,-59),Vector2(4,4),.62],
    ["hen","Poule",.46,Vector3(7,0,-55),Vector2(3.2,3.2),.75],
    ["sheep","Mouton",1.10,Vector3(-21,0,-71),Vector2(6,4),.62],
    ["turkey","Dindon",.70,Vector3(7,0,-66),Vector2(3.5,3.5),.65],
    ["rabbit","Lapin",.37,Vector3(-5,0,-70),Vector2(3.2,3),.66],
    ["donkey","Âne",1.48,Vector3(20,0,-72),Vector2(5,4),.63],
    ["rooster","Coq",.56,Vector3(7,0,-60),Vector2(3.0,2.6),.61],
    ["goose","Oie",.76,Vector3(21,0,-60),Vector2(2.9,2.2),.62]
]
var maze:=Maze.new()
var wildlife:Array[Dictionary]=[]
var farm_model:Node3D
var windmill:AnimationPlayer
var rng:=RandomNumberGenerator.new()
var hedge_mat:StandardMaterial3D
var meadow:StandardMaterial3D
var wood:StandardMaterial3D
var ground_mat:StandardMaterial3D
var roof_mat:StandardMaterial3D
var leaf_mat:StandardMaterial3D
var dirt_mat:StandardMaterial3D
var hay_mat:StandardMaterial3D
var fence_mat:StandardMaterial3D
var wall_positions:Array[Vector3]=[]
var wall_scales:Array[Vector3]=[]
var tree_pos:Array[Vector3]=[]
var grass_pos:Array[Vector3]=[]

func build()->void:
    rng.seed=20810
    meadow=_mat(Color("#789b4a"))
    ground_mat=_mat(Color("#b8aa7b"))
    hedge_mat=_mat(Color("#3a733e"))
    wood=_mat(Color("#795038"))
    roof_mat=_mat(Color("#875137"))
    leaf_mat=_mat(Color("#487c3e"))
    dirt_mat=_mat(Color("#b78b5e"))
    hay_mat=_mat(Color("#d4af52"))
    fence_mat=_mat(Color("#b28a5d"))
    var env:=WorldEnvironment.new()
    var e:=Environment.new()
    e.background_mode=Environment.BG_SKY
    var sky:=Sky.new()
    var atmosphere:=ProceduralSkyMaterial.new()
    atmosphere.sky_top_color=Color("#76b8e4")
    atmosphere.sky_horizon_color=Color("#dce8df")
    atmosphere.ground_bottom_color=Color("#688344")
    atmosphere.ground_horizon_color=Color("#dce8df")
    sky.sky_material=atmosphere
    e.sky=sky
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#ffefd1")
    e.ambient_light_energy=.73
    e.fog_enabled=true
    e.fog_light_color=Color("#cadddc")
    e.fog_density=.0015
    env.environment=e
    add_child(env)
    var sun:=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-48,-35,0)
    sun.light_color=Color("#fff1cc")
    sun.light_energy=1.13
    sun.shadow_enabled=true
    add_child(sun)
    _box(Vector3(0,-.55,-14),Vector3(112,1,160),meadow,true)
    _box(Vector3(0,.01,0),Vector3(Maze.W*Maze.CELL,.035,Maze.H*Maze.CELL),ground_mat,false)
    _box(Vector3(0,.035,46),Vector3(4,.05,19),dirt_mat,false)
    _box(Vector3(0,.035,-54),Vector3(4,.05,36),dirt_mat,false)
    _build_maze()
    _build_clearing()
    _farm()
    _spawn_animals()

func _mat(c:Color)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=c
    m.roughness=.92
    return m

func _box(p:Vector3,s:Vector3,m:Material,solid:bool=false)->MeshInstance3D:
    var n:=MeshInstance3D.new()
    var mesh:=BoxMesh.new()
    mesh.size=s
    n.mesh=mesh
    n.material_override=m
    add_child(n)
    n.position=p
    if solid:_collision(p,s)
    return n

func _collision(p:Vector3,s:Vector3)->void:
    var body:=StaticBody3D.new()
    var col:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=s
    col.shape=box
    body.add_child(col)
    add_child(body)
    body.position=p

func _hedge(p:Vector3,s:Vector3)->void:
    wall_positions.append(p)
    wall_scales.append(s)
    _collision(p,s)

func _build_maze()->void:
    var c:=Maze.CELL
    for y in range(Maze.H):
        for x in range(Maze.W):
            var a:=Vector2i(x,y)
            var p:=maze.center(a)
            if maze.wall(a,0):_hedge(p+Vector3(0,1.8,c*.5),Vector3(c+.6,3.6,.82))
            if maze.wall(a,3):_hedge(p+Vector3(-c*.5,1.8,0),Vector3(.82,3.6,c+.6))
            if x==Maze.W-1 and maze.wall(a,1):_hedge(p+Vector3(c*.5,1.8,0),Vector3(.82,3.6,c+.6))
            if y==Maze.H-1 and maze.wall(a,2):_hedge(p+Vector3(0,1.8,-c*.5),Vector3(c+.6,3.6,.82))
    # Tall outer hedges meet the forest and farm boundary; no bypass around
    # the maze through the edges or by jumping over a normal fence.
    var edge:=Maze.W*c*.5
    for side in [-1,1]:
        _hedge(Vector3(side*edge,1.8,47),Vector3(.88,3.6,25))
        _hedge(Vector3(side*edge,1.8,-60),Vector3(.88,3.6,52))
    _hedge(Vector3(0,1.8,60),Vector3(edge*2,3.6,.88))
    _hedge(Vector3(0,1.8,-86),Vector3(edge*2,3.6,.88))
    var mesh:=BoxMesh.new()
    mesh.size=Vector3.ONE
    _batch(mesh,hedge_mat,wall_positions,wall_scales,Color("#4f8344"))
    # Scalloped foliage along hedge tops, all instanced in one draw call.
    var tops:Array[Vector3]=[]
    var dims:Array[Vector3]=[]
    for i in range(wall_positions.size()):
        var s:=wall_scales[i]
        if maxf(s.x,s.z)>8.:continue
        for j in range(5):
            var shift:=(float(j)-2.)*.95
            tops.append(wall_positions[i]+Vector3(shift if s.x>s.z else 0,1.52,shift if s.z>s.x else 0))
            dims.append(Vector3(.92,.74,.92))
    var sphere:=SphereMesh.new()
    sphere.radial_segments=7
    sphere.rings=4
    _batch(sphere,leaf_mat,tops,dims,Color("#6b9b58"))
    _sign(Vector3(0,0,36.8),Words.get_text(L10n.language,1))
    _sign(Vector3(0,0,-36.8),Words.get_text(L10n.language,3))

func _batch(mesh:Mesh,m:Material,positions:Array[Vector3],scales:Array[Vector3],tint:Color)->void:
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_colors=true
    mm.mesh=mesh
    mm.instance_count=positions.size()
    for i in range(positions.size()):
        mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(scales[i]),positions[i]))
        mm.set_instance_color(i,Color.WHITE.lerp(tint,rng.randf_range(0,.35)))
    var inst:=MultiMeshInstance3D.new()
    inst.multimesh=mm
    inst.material_override=m
    add_child(inst)

func _build_clearing()->void:
    var trunks:Array[Vector3]=[]
    var ts:Array[Vector3]=[]
    var leaves:Array[Vector3]=[]
    var ls:Array[Vector3]=[]
    for i in range(46):
        var x:=rng.randf_range(-36,36)
        if absf(x)<5.:continue
        var z:=rng.randf_range(39,58)
        var h:=rng.randf_range(4.5,7.3)
        trunks.append(Vector3(x,h*.38,z))
        ts.append(Vector3(.55,h*.76,.55))
        leaves.append(Vector3(x,h*.8,z))
        ls.append(Vector3(h*.75,h*.73,h*.74))
        _collision(Vector3(x,1.6,z),Vector3(.55,3.2,.55))
    var trunk:=CylinderMesh.new()
    trunk.radial_segments=8
    _batch(trunk,wood,trunks,ts,Color("#947050"))
    var crown:=SphereMesh.new()
    crown.radial_segments=9
    crown.rings=5
    _batch(crown,leaf_mat,leaves,ls,Color("#91ab52"))
    var flowers:Array[Vector3]=[]
    var sizes:Array[Vector3]=[]
    for i in range(220):
        var x:=rng.randf_range(-36,36)
        if absf(x)<3.:continue
        flowers.append(Vector3(x,.12,rng.randf_range(39,57)))
        sizes.append(Vector3(.19,.28,.19))
    var flower:=SphereMesh.new()
    flower.radial_segments=6
    flower.rings=3
    _batch(flower,_mat(Color("#eac853")),flowers,sizes,Color("#fff0b0"))

func _sign(p:Vector3,title:String)->void:
    _box(p+Vector3(-1.9,1.3,0),Vector3(.15,2.6,.16),wood)
    _box(p+Vector3(1.9,1.3,0),Vector3(.15,2.6,.16),wood)
    _box(p+Vector3(0,2.18,0),Vector3(3.6,.66,.17),wood)
    var label:=Label3D.new()
    label.text=title
    label.font=L10n.font()
    label.font_size=42
    label.pixel_size=.011
    label.modulate=Color("#fff0c7")
    label.position=p+Vector3(0,2.18,.10)
    add_child(label)

func _farm()->void:
    var scene:=load("res://assets/bonus/farm_environment.glb") as PackedScene
    assert(scene!=null,"Missing detailed farm GLB")
    farm_model=scene.instantiate() as Node3D
    farm_model.name="FermeModelee"
    add_child(farm_model)
    farm_model.position=Vector3(0,0,-80)
    windmill=Models.animation_player(farm_model)
    if windmill:
        for clip in windmill.get_animation_list():
            if clip=="RESET":continue
            windmill.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
            windmill.play(clip)
            break
    # Colliders only for substantial objects; never cover the farm entrance,
    # maze exit, existing animal movement areas or the central dirt path.
    _collision(Vector3(0,2.0,-81),Vector3(10,4,7))
    _collision(Vector3(6.9,3.8,-81.7),Vector3(3.2,7.6,3.2))
    _collision(Vector3(-7.2,1.3,-81.65),Vector3(2.4,2.6,2.4))
    _collision(Vector3(-29,1.5,-48),Vector3(7.8,3,5.46))
    _collision(Vector3(28,1.4,-44),Vector3(6.9,2.8,4.83))
    for pos in [Vector3(-10.6,1.5,-80.6),Vector3(10.6,1.5,-80.7),Vector3(-34,1.5,-63),Vector3(33,1.5,-58),Vector3(-32,1.5,-75),Vector3(32,1.5,-75),Vector3(-15,1.5,-79),Vector3(15,1.5,-80),Vector3(-33,1.5,-42),Vector3(32,1.5,-40)]:
        _collision(pos,Vector3(.58,3.,.58))
    _collision(Vector3(-6.48,.65,-75.65),Vector3(3.4,1.3,1.08))
    _collision(Vector3(7.5,1.05,-75.8),Vector3(2.65,2.1,1.6))
    _collision(Vector3(4.55,.65,-76.05),Vector3(.9,1.3,.9))
    _sign(Vector3(0,0,-40),Words.get_text(L10n.language,3).to_upper())

func _spawn_animals()->void:
    for data in ANIMALS:
        var anchor:=Node3D.new()
        anchor.name=String(data[0])
        anchor.set_meta("species",data[0])
        anchor.set_meta("ambient_sound",data[0])
        anchor.add_to_group("ambient_fauna")
        add_child(anchor)
        anchor.position=data[3]
        var model:=Models.attach(anchor,"res://assets/bonus/"+String(data[0])+".glb",float(data[2]))
        assert(model!=null,"Missing original farm animal "+String(data[0]))
        var anim:=Models.animation_player(model)
        if anim:
            for clip in anim.get_animation_list():
                if clip!="RESET":anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
            Models.play_preferred(anim,["idle"])
        wildlife.append({"node":anchor,"anim":anim,"home":data[3],"extent":data[4],"speed":data[5],"wait":rng.randf_range(1.,4.),"target":data[3],"walking":false})

func tick(delta:float,hero:Vector3)->void:
    for a in wildlife:
        var n:Node3D=a.node
        if n.position.distance_to(hero)>46.:continue
        var ap:AnimationPlayer=a.anim
        a.wait-=delta
        if a.walking:
            var direction:Vector3=a.target-n.position
            direction.y=0
            if direction.length()<.22:
                a.walking=false
                a.wait=rng.randf_range(2.,6.)
                Models.play_preferred(ap,["eat","idle","look"])
            else:
                n.position+=direction.normalized()*float(a.speed)*delta
                n.rotation.y=lerp_angle(n.rotation.y,atan2(direction.x,direction.z),minf(1.,delta*5.))
        elif a.wait<=0.:
            var h:Vector3=a.home
            var e:Vector2=a.extent
            a.target=h+Vector3(rng.randf_range(-e.x,e.x),0,rng.randf_range(-e.y,e.y))
            a.walking=true
            Models.play_preferred(ap,["walk"])

