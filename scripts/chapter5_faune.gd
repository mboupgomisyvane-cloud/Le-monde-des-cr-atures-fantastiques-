extends "res://scripts/main.gd"
# Exploration preview only: never changes the rescue count, quest or boss of chapter 5.
const FAUNA := [
    ["Renard à neuf queues du désert","CH5-Renard-9-Queues-Anime-Optimise.glb",Vector3(-19,0,-13),2.0,1.3,1.2],
    ["Dromadaire mystique","CH5-Dromadaire-Mystique-Anime-Optimise.glb",Vector3(20,0,-24),2.8,1.1,1.9],
    ["Scorpion de braise","CH5-Scorpion-de-Braise-Anime-Optimise.glb",Vector3(-26,0,-43),1.25,1.4,1.1],
    ["Phénix solaire","CH5-Phenix-Solaire-Anime-Optimise.glb",Vector3(0,5,-58),2.0,1.6,1.5],
    ["Lion des sables","CH5-Lion-des-Sables-Anime-Optimise.glb",Vector3(24,0,-67),2.2,1.4,1.1]
]
var animals: Array[Dictionary]=[]
var time_alive:=0.0
var leaving:=false
var info: Label
var preview_return: Node3D
var desert_rng:=RandomNumberGenerator.new()

func _ready() -> void:
    if Updater.resume_game: _load_state()
    spawn_position=Vector3(0,.25,9)
    desert_rng.seed=5012026
    _make_desert()
    _spawn_player()
    _make_preview_ui()
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available(): _build_touch_controls()

func _make_desert() -> void:
    var env:=WorldEnvironment.new()
    env.environment=Environment.new()
    var e:=env.environment
    e.background_mode=Environment.BG_SKY
    e.sky=Sky.new()
    var m:=ProceduralSkyMaterial.new()
    m.sky_top_color=Color("#3c709b")
    m.sky_horizon_color=Color("#f9cd91")
    m.ground_horizon_color=Color("#dfad6c")
    m.ground_bottom_color=Color("#68462e")
    m.sun_angle_max=15.0
    e.sky.sky_material=m
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#e9d8c0")
    e.ambient_light_energy=.75
    add_child(env)
    var sun:=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-53,-35,0)
    sun.light_color=Color("#ffe1a3")
    sun.light_energy=1.25
    sun.shadow_enabled=true
    add_child(sun)
    var ground:=StaticBody3D.new()
    add_child(ground)
    ground.position=Vector3(0,-.55,-31)
    var floor_mesh:=MeshInstance3D.new()
    var slab:=BoxMesh.new()
    slab.size=Vector3(130,1,145)
    floor_mesh.mesh=slab
    floor_mesh.material_override=Visuals.material(Color("#cfa467"))
    ground.add_child(floor_mesh)
    var collision:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=slab.size
    collision.shape=box
    ground.add_child(collision)
    # Decorative dunes and stones outside the animals' paths; no walk-through obstacles on route.
    for i in range(36):
        var dune:=MeshInstance3D.new()
        var d:=SphereMesh.new()
        d.radial_segments=24
        d.rings=12
        dune.mesh=d
        var side: float=-1.0 if i%2==0 else 1.0
        dune.position=Vector3(side*desert_rng.randf_range(42,59),-1.0,desert_rng.randf_range(-100,30))
        dune.scale=Vector3(desert_rng.randf_range(12,23),desert_rng.randf_range(3,8),desert_rng.randf_range(8,19))
        dune.material_override=Visuals.material(Color("#d7ad72").lerp(Color("#b7804f"),desert_rng.randf()*.5))
        add_child(dune)
    for i in range(30):
        var x:=desert_rng.randf_range(-37,37)
        var z:=desert_rng.randf_range(-82,13)
        if absf(x)<7: continue
        var safe:=true
        for data in FAUNA:
            if Vector3(x,0,z).distance_to(Vector3(data[2].x,0,data[2].z))<8: safe=false
        if not safe: continue
        var rock:=StaticBody3D.new()
        rock.position=Vector3(x,.3,z)
        var geo:=MeshInstance3D.new()
        var s:=SphereMesh.new()
        s.radial_segments=8
        s.rings=4
        geo.mesh=s
        geo.scale=Vector3(desert_rng.randf_range(.8,2),desert_rng.randf_range(.7,1.4),desert_rng.randf_range(.8,1.7))
        geo.material_override=Visuals.material(Color("#aa794d"))
        rock.add_child(geo)
        var col:=CollisionShape3D.new()
        var rs:=BoxShape3D.new()
        rs.size=geo.scale*.7
        col.shape=rs
        rock.add_child(col)
        add_child(rock)
    preview_return=PortalScript.new()
    preview_return.position=Vector3(0,0,15)
    add_child(preview_return)
    preview_return.set_open(true)
    _label_3d(preview_return,"RETOUR • CITÉ MAGIQUE",6.3,Color("#a8e8ff"))
    for i in range(FAUNA.size()):
        var data: Array=FAUNA[i]
        var creature:=Node3D.new()
        creature.name=String(data[0])
        creature.position=data[2]
        add_child(creature)
        var model:=Models.attach(creature,Models.ROOT+String(data[1]),float(data[3]))
        if model==null:
            push_error("CH5 missing: "+String(data[1]))
            creature.queue_free()
            continue
        creature.set_meta("source_glb",String(data[1]))
        var ap:=Models.animation_player(model)
        for clip in ap.get_animation_list():
            if String(clip) in ["idle_clean","walk_clean","run_clean","fly_clean","glide_clean"]:
                ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
        ap.play("fly_clean" if i==3 else "idle_clean",.18)
        _label_3d(creature,String(data[0]),float(data[3])+0.75,Color("#ffe1a2"))
        animals.append({"node":creature,"ap":ap,"origin":data[2],"speed":float(data[4]),"period":float(data[5]),"phase":float(i)*1.6,"fly":i==3,"index":i})

func _make_preview_ui() -> void:
    var layer:=CanvasLayer.new()
    add_child(layer)
    info=_hud_label("CHAPITRE 5 • FAUNE DU DÉSERT\nExploration libre — aperçu, sans quête ni boss.",Color("#fff6d5"),22)
    info.position=Vector2(18,18)
    layer.add_child(info)
    var back:=Button.new()
    back.text="Retour à la cité"
    back.custom_minimum_size=Vector2(190,54)
    back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    back.offset_left=-215
    back.offset_right=-16
    back.offset_top=17
    back.offset_bottom=71
    layer.add_child(back)
    back.pressed.connect(_leave_preview)
    var home:=Button.new()
    home.text="Accueil"
    home.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    home.offset_left=-215
    home.offset_right=-16
    home.offset_top=80
    home.offset_bottom=125
    layer.add_child(home)
    home.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/menu.tscn"))

func _process(delta: float) -> void:
    if leaving or not is_instance_valid(player): return
    time_alive+=delta
    var close:=false
    for a in animals:
        var n: Node3D=a.node
        var ap: AnimationPlayer=a.ap
        var distance:=n.position.distance_to(player.position)
        var visible:=distance<34.0
        n.visible=visible
        if not visible:
            if ap.is_playing():ap.pause()
            continue
        var t:=time_alive+float(a.phase)
        var flight: bool=a.fly
        var moving: bool=flight or fmod(t,9.0)<5.4
        var theta:=t*.20*float(a.speed)
        var desired: Vector3=a.origin+Vector3(sin(theta)*3.7, (sin(theta)*.6 if flight else 0.0),cos(theta)*3.7)
        var v:=desired-n.position
        if moving and v.length()>.05:
            n.position=n.position.move_toward(desired,delta*float(a.speed))
            n.rotation.y=lerp_angle(n.rotation.y,atan2(v.x,v.z),1.0-exp(-4.0*delta))
        var clip: String="fly_clean" if flight else ("walk_clean" if moving else "idle_clean")
        if ap.current_animation!=clip or not ap.is_playing():ap.play(clip,.22)
    var diff:=player.position-preview_return.position
    close=absf(diff.x)<3.2 and absf(diff.z)<3.0
    if is_instance_valid(mobile_controls):
        mobile_controls.set_interaction("RETOUR",close)
        mobile_controls.set_attack_ready(false)
        if mobile_controls.consume_interact() and close:_leave_preview()
        mobile_controls.consume_attack()
    if diff.length()<1.25:_leave_preview()
    if player.position.y<-4 or absf(player.position.x)>59 or player.position.z>37 or player.position.z<-101:
        player.position=Vector3(0,.25,9)
        player.velocity=Vector3.ZERO

func _physics_process(_delta: float) -> void:
    pass

func interact() -> void:
    if player.position.distance_to(preview_return.position)<4:_leave_preview()

func attack() -> void:
    pass

func _save_progress() -> void:
    pass

func _leave_preview() -> void:
    if leaving: return
    leaving=true
    Updater.resume_game=true
    get_tree().call_deferred("change_scene_to_file","res://scenes/main.tscn")
