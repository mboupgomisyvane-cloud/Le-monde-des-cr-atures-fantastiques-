extends Node3D
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
## Campaign episode. Save names stay compatible with version 1.6.8.
const CHAPTER=9
const Archive=preload("res://scripts/cinema_archive.gd")
var replay:Dictionary={}
const Campaign=preload("res://scripts/late_campaign.gd")
var film=preload("res://scripts/late_films.gd").new()
var intro_seen:=false
var outro_seen:=false
const PortalScript=preload("res://scripts/portal.gd")
const Waypoint=preload("res://scripts/waypoint.gd")
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Quality=preload("res://scripts/visual_quality.gd")
const Player=preload("res://scripts/player.gd")
const Controls=preload("res://scripts/touch_controls.gd")
const Creature=preload("res://scripts/ch8_creature.gd")
const Quest=preload("res://scripts/ch9_quest.gd")
const Boss=preload("res://scripts/ch9_boss.gd")
const Profiles=preload("res://scripts/ch9_profiles.gd")
const ASSETS="res://assets/ch9/"
const SLEIGH_GLB=ASSETS+"CHK-Traineau-Noel-v1.0.glb"
const SAVE="user://chapter9.cfg"
const CANDIES=["cadeau_perdu.glb","cadeau_perdu.glb","cadeau_perdu.glb"]
const CANDY_NAMES=["Cadeau perdu 1","Cadeau perdu 2","Cadeau perdu 3"]
var quest=Quest.new()
var player: CharacterBody3D
var mobile_controls: Control
var actors: Array[Node3D]=[]
var candy_nodes: Dictionary={}
var loaded_models: Dictionary={}
var status_label: Label
var message_label: Label
var objective_label: Label
var notice_time:=0.0
var world: Node3D
var stream: Node3D
var target: Node3D
var guards: Array[Dictionary]=[]
var freed: Array[String]=[]
var defeated: Array[String]=[]
var attack_timer:=0.0
var life:=5
var life_label: Label
var save_timer:=0.0
var boss:CharacterBody3D
var boss_defeated:=false
var chapter_complete:=false
var campaign_active:=false
var portal:Node3D
var return_portal:Node3D
var return_armed:=false
var exit_armed:=false
var prev_z:=0.0
var leaving:=false
var xp:=0
var primary_compass:Control
var secondary_compass:Control
var citizens:Array[Dictionary]=[]
var region_label:Label
var scenery_count:=0
var boss_label:Label
var boss_bar:ProgressBar
var completion_layer:CanvasLayer
var hurt_cooldown:=0.0
var saved_position:=Vector3.INF
var packages:Array[Node3D]=[]
var conveyor_clock:=0.0
var sleigh:Node3D
var sleigh_model:Node3D
var sleigh_chassis:Node3D
var sleigh_seat:Node3D
var sleigh_anim:AnimationPlayer
var sleigh_collision:StaticBody3D
var departure_active:=false
var elves:Array[Node3D]=[]

func _ready() -> void:
    world=Node3D.new()
    world.name="Usine"
    add_child(world)
    add_child(quest)
    replay=Archive.request(self)
    if replay.is_empty():
        _load_quest()
        _sync_progress()
    else:
        _load_quest()
        campaign_active=false
        intro_seen=false
        chapter_complete=false
        if replay.event in ["intro","rescue"]:
            freed.clear()
            defeated.clear()
            boss_defeated=false
            quest.load_data({})
        else:
            freed.assign(replay.rescued)
            defeated.assign(freed)
            boss_defeated=true
            if bool(replay.side_done):quest.load_data({"state":"completed","collected":Quest.IDS})
        saved_position=Vector3.INF
    life=max_health()
    _make_world()
    _make_player()
    _make_creatures()
    _make_candies()
    _make_boss()
    _make_portal()
    _make_residents()
    _make_ui()
    var origin:=Campaign.from_chapter(self) if replay.is_empty() else 0
    if origin>CHAPTER:
        player.position=portal.position+Vector3(0,.15,5.2)
    elif origin==0 and saved_position.is_finite() and absf(saved_position.x)<(47 if CHAPTER==8 else 35) and absf(saved_position.z)<74 and saved_position.y>-.7 and saved_position.y<8:
        player.position=saved_position
        # Older builds saved John on the plane of the gate or just behind it.
        var off:=player.position-portal.position
        if absf(off.x)<3.6 and absf(off.z)<3.2:
            player.position=portal.position+Vector3(0,.15,3.8)
    if replay.is_empty() and origin==0:_restore_manual_checkpoint()
    Quality.attach_life(world,player,CHAPTER)
    AudioDirector.enter_chapter(self,CHAPTER,player)
    prev_z=player.position.z
    if chapter_complete:_say("Portail ouvert ! Avance ou touche PORTAIL pour poursuivre.")
    elif boss_defeated:_say("John, franchis le portail du quai !")
    quest.changed.connect(_quest_changed)
    _refresh_quest()
    add_child(film)
    film.setup(self,CHAPTER)
    if not replay.is_empty():
        _replay_film.call_deferred()
        return
    if not intro_seen:film.play("intro",null,_finish_intro)

func _replay_film()->void:
    var event:String=replay.event
    var subject:Node3D
    if event=="rescue":
        for a in actors:
            if String(a.name)==String(replay.subject):
                subject=a
                break
        if not is_instance_valid(subject):
            Archive.finish(self)
            return
        player.global_position=subject.global_position+Vector3(-2.2,.12,2.4)
        var seal:=subject.get_node_or_null("Sceau") as Node3D
        if seal:seal.hide()
    film.play(event,subject,func():Archive.finish(self))

func _finish_intro():
    intro_seen=true
    _save_quest()

func _material(color:Color) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.roughness=.76
    
    return m

func _box(p:Vector3,size:Vector3,color:Color,collision:bool=false) -> Node3D:
    var n:Node3D=StaticBody3D.new() if collision else Node3D.new()
    world.add_child(n)
    n.position=p
    var mesh:=MeshInstance3D.new()
    var box:=BoxMesh.new()
    box.size=size
    mesh.mesh=box
    mesh.material_override=_material(color)
    n.add_child(mesh)
    if collision:
        var col:=CollisionShape3D.new()
        var shape:=BoxShape3D.new()
        shape.size=size
        col.shape=shape
        n.add_child(col)
    return n

func _prop(file:String,p:Vector3,height:float,solid:bool=false,angle:float=0.0,max_width:float=0.0,max_length:float=0.0) -> Node3D:
    var holder:=Node3D.new()
    world.add_child(holder)
    holder.position=p
    var model:=Models.attach(holder,ASSETS+file,height,max_width,max_length)
    assert(model!=null,"Missing CH8 prop "+file)
    if model==null: return holder
    holder.rotation.y=angle
    loaded_models[file]=true
    scenery_count+=1
    var ap:=Models.animation_player(model)
    if ap!=null:
        Models.play_preferred(ap,["idle","loop","flow","rotation","wind","flutter"])
        if ap.current_animation!="":ap.get_animation(ap.current_animation).loop_mode=Animation.LOOP_LINEAR
    if solid:
        var local_bounds:=Models.mesh_bounds(model)
        var body:=StaticBody3D.new()
        holder.add_child(body)
        var col:=CollisionShape3D.new()
        var shape:=BoxShape3D.new()
        shape.size=Vector3(maxf(.5,local_bounds.size.x*.78),maxf(.5,local_bounds.size.y*.70),maxf(.5,local_bounds.size.z*.78))
        col.shape=shape
        col.position=Vector3(local_bounds.get_center().x,shape.size.y*.5,local_bounds.get_center().z)
        body.add_child(col)
    return holder

func _make_world() -> void:
    var env:=WorldEnvironment.new()
    var e:=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#151b26")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#edd6b8")
    e.ambient_light_energy=.75
    env.environment=e
    add_child(env)
    # The entire traversable level is inside a tall, enclosed factory envelope.
    _box(Vector3(0,-.35,0),Vector3(72,.7,150),Color("#706154"),true)
    _box(Vector3(-36,8,0),Vector3(1,16,150),Color("#633433"),true)
    _box(Vector3(36,8,0),Vector3(1,16,150),Color("#633433"),true)
    _box(Vector3(0,8,75),Vector3(72,16,1),Color("#513438"),true)
    _box(Vector3(0,8,-75),Vector3(72,16,1),Color("#513438"),true)
    _box(Vector3(0,16,0),Vector3(72,.8,150),Color("#342d30"),true)
    for z in range(-68,70,10):
        _box(Vector3(0,14.4,z),Vector3(71,1.2,.65),Color("#263b3d"))
        for x in [-34,34]:
            _box(Vector3(x,7,z),Vector3(1.0,14,1),Color("#443c35"),true)
        for x in [-18,0,18]:
            _box(Vector3(x,12.7,z),Vector3(2,.25,.8),Color("#f5d38d"))
            var lamp:=OmniLight3D.new()
            lamp.light_color=Color("#ffd6a2") if x!=0 else Color("#d0e7f6")
            lamp.light_energy=2.2
            lamp.omni_range=22
            world.add_child(lamp);lamp.position=Vector3(x,12,z)
    # Inlaid tile joints and rails separate the walking path and machine areas.
    for z in range(-72,73,4):
        _box(Vector3(0,.015,z),Vector3(70,.035,.065),Color("#514646"))
    for x in [-27,-8,8,27]:
        _box(Vector3(x,.025,0),Vector3(.1,.04,145),Color("#c6a463"))
    for z in [-35,0,38]:
        for side in [-1,1]:
            _box(Vector3(side*25,3.8,z),Vector3(21,7.6,.7),Color("#415b55"),true)
            _box(Vector3(side*25,7.8,z),Vector3(21,.3,1),Color("#bf985c"))
    # Toy assembly area: work tables, wheels, toy parts and decorative packages.
    for i in range(6):
        var z:=14.0+i*3.1
        _box(Vector3(-25,.63,z),Vector3(4,1.15,1.7),Color("#77523b"),true)
        _box(Vector3(-25,1.27,z),Vector3(4.2,.18,1.9),Color("#c9995d"))
        for j in range(3):_parcel(world,Vector3(-26.2+j*1.15,1.4,z),.40,Color("#8a3543") if j%2==0 else Color("#437b69"))
    # Working conveyor; belt and rollers move packaged toys in the wrapping room.
    _box(Vector3(24,.58,-11),Vector3(3.2,1.15,20),Color("#233d42"),true)
    _box(Vector3(24,1.19,-11),Vector3(2.9,.12,19.5),Color("#34363e"))
    for j in range(20):_box(Vector3(24,1.27,-20+j*.95),Vector3(2.9,.06,.12),Color("#b4ac96"))
    for i in range(7):packages.append(_parcel(world,Vector3(24,1.35,-20+i*2.6),.65,Color("#9b344b") if i%2==0 else Color("#356f65")))
    # Warehouse racks (clear aisles and a hidden gift at the end of the shelves).
    for z in [-30,-24,-18,-12,-6]:
        for x in [-29,-20]:
            for level in range(3):
                _box(Vector3(x,.3+level*1.8,z),Vector3(4.5,.20,1.8),Color("#b78d59"),true)
                for j in range(3):_parcel(world,Vector3(x-1.3+j*1.3,.44+level*1.8,z),.85,Color("#9c3541") if (j+level)%2==0 else Color("#376f5a"))
            for dx in [-2.15,2.15]:_box(Vector3(x+dx,2.5,z),Vector3(.16,5.1,1.9),Color("#3d5150"),true)
    # Magical machinery: brass charging cylinders and illuminated control panels.
    for x in [-27,27]:
        for z in [-42,-52]:
            _box(Vector3(x,2.3,z),Vector3(5.2,4.6,4.5),Color("#2f5052"),true)
            _box(Vector3(x,4.75,z),Vector3(5.5,.3,4.9),Color("#a87d45"))
            _box(Vector3(x,2.6,z+2.28),Vector3(3.2,1.3,.08),Color("#71d9b8"))
            for j in range(3):_box(Vector3(x-1.3+j*1.3,1.1,z+2.3),Vector3(.35,.35,.1),Color("#edb75c"))
    # Santa's office and a narrow secret passage behind the wrapping shelves.
    _box(Vector3(-22,.55,60),Vector3(6,1.1,2.5),Color("#70412f"),true)
    _box(Vector3(-22,1.2,60),Vector3(6.3,.2,2.8),Color("#b88d50"))
    _box(Vector3(-28,3.5,56),Vector3(.6,7,10),Color("#5a3d32"),true)
    _box(Vector3(-25,3.4,5),Vector3(.6,6.8,12),Color("#735342"),true)
    _box(Vector3(-31,3.4,5),Vector3(.6,6.8,12),Color("#735342"),true)
    _sign("BUREAU DU PÈRE NOËL",Vector3(-20,5,54))
    _sign("ATELIER DES JOUETS",Vector3(-19,5,34))
    _sign("EMBALLAGE",Vector3(22,5,34))
    _sign("ENTREPÔT DE CADEAUX",Vector3(-20,5,-4))
    _sign("MACHINES MAGIQUES",Vector3(0,6,-36))
    _sign("QUAI DU TRAÎNEAU",Vector3(0,7,-61))
    _make_sleigh()
    for i in range(2):
        var elf:=Node3D.new();world.add_child(elf);elf.position=Vector3(14+i*1.6,.1,-57);elves.append(elf)
        _elf_part(elf,Vector3(0,.66,0),.24,.62,Color("#285e47"))
        _elf_part(elf,Vector3(0,1.13,0),.20,.40,Color("#d9b18a"))
        for side in [-1,1]:
            _elf_part(elf,Vector3(side*.15,.22,0),.09,.42,Color("#a72f3c"))
            _elf_part(elf,Vector3(side*.28,.69,0),.09,.36,Color("#285e47"))
            _elf_part(elf,Vector3(side*.20,1.16,0),.07,.15,Color("#d9b18a"))
        _box_local(elf,Vector3(0,.51,0),Vector3(.48,.1,.38),Color("#332b2b"))
        var hat:=CylinderMesh.new();hat.top_radius=0.0;hat.bottom_radius=.25;hat.height=.42
        var cap:=MeshInstance3D.new();cap.mesh=hat;cap.material_override=_material(Color("#b13d4a"));elf.add_child(cap);cap.position.y=1.48
        _elf_part(elf,Vector3(0,1.71,0),.075,.15,Color("#eee0ca"))


func _make_sleigh()->void:
    sleigh=Node3D.new()
    sleigh.name="Traîneau de Noël CHK"
    world.add_child(sleigh)
    sleigh.position=Vector3(17,.06,-60)
    # The original supplied GLB, including all 19 materials and five clips.
    # The same instance is used for exploration, the intro and the departure.
    sleigh_model=Models.attach(sleigh,SLEIGH_GLB,2.55,3.8,4.8)
    assert(sleigh_model!=null,"Missing original CHK Christmas sleigh")
    if sleigh_model==null:return
    sleigh.set_meta("source_glb",SLEIGH_GLB)
    sleigh_anim=Models.animation_player(sleigh_model)
    sleigh_chassis=sleigh_model.find_child("Chassis_Pivot",true,false) as Node3D
    if sleigh_chassis==null:sleigh_chassis=sleigh_model
    sleigh_seat=sleigh_model.find_child("Caisse__VAR_Velours_Siege",true,false) as Node3D
    if sleigh_seat==null:sleigh_seat=sleigh_chassis
    var bounds:=Models.mesh_bounds(sleigh_model)
    sleigh_collision=StaticBody3D.new()
    sleigh_collision.name="CollisionTraîneau"
    sleigh.add_child(sleigh_collision)
    var box:=BoxShape3D.new()
    box.size=Vector3(bounds.size.x*.85,bounds.size.y*.61,bounds.size.z*.85)
    var col:=CollisionShape3D.new()
    col.shape=box
    col.position.y=box.size.y*.5
    sleigh_collision.add_child(col)
    for name in ["Lanterne_Gauche","Lanterne_Droite"]:
        var lamp:=sleigh_model.find_child(name,true,false) as Node3D
        if lamp!=null:
            var glow:=OmniLight3D.new()
            glow.light_color=Color(1.0,.73,.35)
            glow.light_energy=.45
            glow.omni_range=2.2
            lamp.add_child(glow)
    _sleigh_clip("Repos",true)

func _sleigh_clip(clip:String,loop:bool=false)->void:
    if not is_instance_valid(sleigh_anim) or not sleigh_anim.has_animation(clip):return
    sleigh_anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
    sleigh_anim.play(clip,.14)


func _elf_part(parent:Node3D,p:Vector3,radius:float,height:float,color:Color):
    var m:=MeshInstance3D.new();var shape:=CapsuleMesh.new();shape.radius=radius;shape.height=height;m.mesh=shape;m.material_override=_material(color);parent.add_child(m);m.position=p
func _box_local(parent:Node3D,p:Vector3,size:Vector3,color:Color)->Node3D:
    var n:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=size;n.mesh=b;n.material_override=_material(color);parent.add_child(n);n.position=p;return n
func _parcel(parent:Node3D,p:Vector3,size:float,color:Color)->Node3D:
    var n:=Node3D.new();parent.add_child(n);n.position=p
    _box_local(n,Vector3(0,size*.5,0),Vector3.ONE*size,color)
    _box_local(n,Vector3(0,size*.5,0),Vector3(size*.17,size*1.02,size*1.02),Color("#e8c77d"))
    _box_local(n,Vector3(0,size*.5,0),Vector3(size*1.02,size*1.025,size*.17),Color("#e8c77d"))
    return n
func _sign(label:String,p:Vector3):
    var n:=Label3D.new();n.text=L10n.display(label);n.font_size=68;n.pixel_size=.022;n.modulate=Color("#f3d9a2");n.outline_size=12;n.billboard=BaseMaterial3D.BILLBOARD_ENABLED;world.add_child(n);n.position=p
func _departure():
    if OS.get_environment("CHK_SKIP_FILMS")=="1":return
    departure_active=true
    player.set_physics_process(false);player.set_process_unhandled_input(false)
    var screen:Array=[]
    for layer in get_children():
        if layer is CanvasLayer and layer.visible:
            screen.append(layer)
            layer.hide()
    for badge in find_children("*","Label3D",true,false):
        if badge.visible:
            badge.hide()
            screen.append(badge)
    var camera:=Camera3D.new()
    add_child(camera)
    camera.current=true
    _sleigh_shot(0.,camera)
    var camera_move:=create_tween()
    camera_move.tween_method(_sleigh_shot.bind(camera),0.,1.,6.7)
    _say("Les cadeaux sont retrouvés ! Le traîneau se prépare au départ.")
    _sleigh_clip("Embarquement")
    var boarding:=create_tween().set_parallel(true)
    for i in range(elves.size()):
        var elf:Node3D=elves[i]
        var seat_local:=sleigh.to_local(sleigh_seat.global_position)+Vector3(-.48+.96*i,.17,-.10)
        var goal:=sleigh.to_global(seat_local)
        var hop:=elf.global_position.lerp(goal,.64)+Vector3.UP*.35
        boarding.tween_property(elf,"global_position",hop,.85).set_trans(Tween.TRANS_SINE)
        boarding.tween_property(elf,"global_position",goal,.85).set_delay(.85).set_trans(Tween.TRANS_SINE)
    await boarding.finished
    for elf in elves:elf.reparent(sleigh_chassis,true)
    # Parked collision is genuine; the scripted takeoff must not drag a
    # static obstacle through the dock, so disable it during the flight.
    sleigh_collision.collision_layer=0
    sleigh_collision.collision_mask=0
    _sleigh_clip("Trajet",true)
    var tween:=create_tween()
    tween.tween_property(sleigh,"position",Vector3(17,5.9,-69.3),4.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tween.tween_callback(_sleigh_clip.bind("Freinage",false))
    tween.tween_property(sleigh,"position",Vector3(17,7,-71),.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    await tween.finished
    _sleigh_clip("Arrivee")
    if camera_move.is_valid():camera_move.kill()
    camera.queue_free()
    for item in screen:
        if is_instance_valid(item):item.show()
    if is_instance_valid(mobile_controls):mobile_controls.clear_all()
    var player_camera:=player.find_children("*","Camera3D",true,false)[0] as Camera3D;player_camera.current=true
    player.set_physics_process(true);player.set_process_unhandled_input(true);departure_active=false
    _say("Merci John ! Les cadeaux peuvent être distribués.")

func _sleigh_shot(t:float,camera:Camera3D):
    var lift:=smoothstep(.26,1.,t)
    # Front three-quarter shot keeps the new sculpted front, runners and
    # lanterns in view as it lifts off. Camera follows the real chassis.
    camera.position=sleigh.global_position+Vector3(-6.0+lift*1.8,2.65+lift*1.55,-6.4+lift*10.0)
    camera.fov=53.+lift*7.
    camera.look_at(sleigh.global_position+Vector3.UP*1.30)

func _make_player() -> void:
    player=CharacterBody3D.new()
    player.name="Joueur"
    player.set_meta("hero_name","John")
    player.set_script(Player)
    player.position=Vector3(0,.15,67)
    add_child(player)
    var col:=CollisionShape3D.new()
    var cap:=CapsuleShape3D.new()
    cap.radius=.42
    cap.height=1.8
    col.shape=cap
    col.position.y=.9
    player.add_child(col)
    var hero:=Models.attach(player,Models.PLAYER,1.8)
    assert(hero!=null)
    Wardrobe.apply(hero,9)
    var pivot:=Node3D.new()
    pivot.position.y=1.63
    player.add_child(pivot)
    var arm:=SpringArm3D.new()
    arm.name="CameraArm"
    arm.spring_length=5.2
    var collision:=SphereShape3D.new()
    collision.radius=.18
    arm.shape=collision
    pivot.add_child(arm)
    arm.add_excluded_object(player.get_rid())
    var camera:=Camera3D.new()
    camera.fov=65
    camera.current=true
    arm.add_child(camera)
    player.configure_model(hero,null,col,pivot)

func _make_creatures() -> void:
    var ids=["alligator_rouages","tigre_rubans","panda_peluches","perroquet_jouets","girafe_cadeaux","pere_noel"]
    var locations=[Vector3(13,.05,-28),Vector3(14,.05,-5),Vector3(-12,.08,35),Vector3(15,1.0,20),Vector3(-14,.05,8),Vector3(-16,.08,55)]
    var heights=[1.6,1.5,1.4,1.2,2.7,1.8]
    for i in range(ids.size()):
        var id:String=ids[i]
        var actor=Creature.new()
        actor.name=id
        actor.position=locations[i]
        add_child(actor)
        var file:String=id+".glb"
        var model:=Models.attach(actor,ASSETS+file,float(heights[i]))
        assert(model!=null,id)
        if model==null:continue
        loaded_models[file]=true
        var profile:Dictionary=Profiles.ITEMS[id].duplicate(true)
        if i==4:profile["range"]=1.2
        actor.set_meta("original_speed",profile.speed)
        if i<5 and id not in freed:profile.speed=0.0
        actor.configure(profile,model,0.0)
        actor.target=player
        # Keep the player in control; creatures have their own bounded territories.
        actor.interacted.connect(_on_actor)
        actor.set_meta("title",profile.nom)
        _nameplate(actor,profile.nom,float(heights[i])+0.65)
        if i<5 and id not in freed:_make_seal(actor,float(heights[i]))
        actor.add_to_group("ambient_fauna")
        actors.append(actor)
        if i<5 and id not in freed and id not in defeated:
            _make_guard(id,Vector3(locations[i].x+3.0,.05,locations[i].z+2.0))


func _make_guard(id:String,pos:Vector3) -> void:
    var body:=CharacterBody3D.new()
    body.name="Gardien_"+id
    add_child(body)
    body.position=pos
    var col:=CollisionShape3D.new()
    var cap:=CapsuleShape3D.new()
    cap.height=1.8
    cap.radius=.4
    col.shape=cap
    col.position.y=.9
    body.add_child(col)
    var model:=Models.attach(body,"res://assets/guards/gardien-forestier.glb",1.8)
    assert(model!=null,"Gardien original requis")
    body.set_meta("title","Gardien de la créature")
    _nameplate(body,"Gardien",2.1)
    guards.append({"body":body,"model":model,"home":pos,"id":id,"hp":2+mini(8,int((maxi(8,hero_level())-1)*.52)),"timer":0.0})

func _near_guard() -> Dictionary:
    var best:Dictionary={}
    var distance:=3.6
    for g in guards:
        if g.hp<=0 or not is_instance_valid(g.body):continue
        var d:float=g.body.global_position.distance_to(player.global_position)
        if d<distance:distance=d;best=g
    return best

func _guard_tick(delta:float) -> void:
    for g in guards:
        if g.hp<=0 or not is_instance_valid(g.body):continue
        var body:CharacterBody3D=g.body
        var diff:Vector3=player.position-body.position
        diff.y=0
        var home:Vector3=g.home-body.position
        home.y=0
        var dir:=Vector3.ZERO
        var clip:="idle"
        g.timer=maxf(0,float(g.timer)-delta)
        if diff.length()<7.0 and home.length()<10.0:
            if diff.length()>1.75:dir=diff.normalized();clip="walk"
            elif g.timer<=0:
                g.timer=1.8
                clip="attack"
                _damage_player()
        elif home.length()>.65:dir=home.normalized();clip="walk"
        body.velocity.x=dir.x*2.15
        body.velocity.z=dir.z*2.15
        body.velocity.y=0 if body.is_on_floor() else body.velocity.y-9.8*delta
        body.move_and_slide()
        if diff.length()>.01 and (dir.length()>.01 or diff.length()<7.0):body.rotation.y=lerp_angle(body.rotation.y,atan2(diff.x,diff.z),minf(1,delta*8))
        var ap:=Models.animation_player(g.model)
        if ap!=null:Models.play_preferred(ap,[clip,"idle"])

func _nameplate(n:Node3D,title:String,height:float) -> void:
    var label:=Label3D.new()
    label.text=L10n.display(title)
    label.position.y=height
    label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size=42
    label.outline_size=10
    label.pixel_size=.007
    label.visibility_range_end=32.0
    n.add_child(label)

func _make_candies() -> void:
    var positions=[Vector3(-22,.25,14),Vector3(27,.25,-14),Vector3(-22,.25,-53)]
    for i in range(3):
        var candy:=_prop(CANDIES[i],positions[i],.8)
        candy.set_meta("title",CANDY_NAMES[i])
        candy.set_meta("candy",Quest.IDS[i])
        _nameplate(candy,CANDY_NAMES[i],1.2)
        candy.visible=Quest.IDS[i] not in quest.collected
        candy_nodes[Quest.IDS[i]]=candy

func _make_ui() -> void:
    var layer:=CanvasLayer.new()
    add_child(layer)
    var hud:=Control.new()
    layer.add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var panel:=PanelContainer.new()
    panel.position=Vector2(16,14)
    panel.custom_minimum_size=Vector2(510,130)
    var style:=StyleBoxFlat.new()
    style.bg_color=Color("#371d41df")
    style.border_color=Color("#bd7ea9")
    style.set_border_width_all(2)
    style.shadow_color=Color(0,0,0,.35)
    style.shadow_size=6
    style.shadow_offset=Vector2(0,3)
    style.set_corner_radius_all(16)
    style.content_margin_left=16
    style.content_margin_right=16
    style.content_margin_top=10
    style.content_margin_bottom=10
    panel.add_theme_stylebox_override("panel",style)
    hud.add_child(panel)
    var column:=VBoxContainer.new()
    panel.add_child(column)
    var title:=Label.new()
    title.text=L10n.display("CHAPITRE 9 • USINE DU PÈRE NOËL")
    title.add_theme_font_size_override("font_size",23)
    column.add_child(title)
    life_label=Label.new()
    column.add_child(life_label)
    region_label=Label.new()
    column.add_child(region_label)
    status_label=Label.new()
    status_label.add_theme_font_size_override("font_size",21)
    column.add_child(status_label)
    objective_label=Label.new()
    column.add_child(objective_label)
    boss_label=Label.new()
    column.add_child(boss_label)
    boss_bar=ProgressBar.new()
    boss_bar.max_value=Boss.MAX_HP
    boss_bar.show_percentage=false
    boss_bar.custom_minimum_size.y=12
    var fill:=StyleBoxFlat.new()
    fill.bg_color=Color("#ef5a5a")
    fill.set_corner_radius_all(6)
    boss_bar.add_theme_stylebox_override("fill",fill)
    column.add_child(boss_bar)
    message_label=Label.new()
    message_label.add_theme_font_size_override("font_size",17)
    column.add_child(message_label)
    var back:=Button.new()
    back.text=preload("res://scripts/immersion_words.gd").label(L10n.language,2)
    back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    back.offset_left=-130
    back.offset_right=-16
    back.offset_top=14
    back.offset_bottom=64
    hud.add_child(back)
    back.pressed.connect(func():Updater.show_settings(self))
    primary_compass=Waypoint.new()
    primary_compass.heading="QUÊTE PRINCIPALE"
    hud.add_child(primary_compass)
    primary_compass.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    primary_compass.offset_left=-485;primary_compass.offset_right=-261
    primary_compass.offset_top=14;primary_compass.offset_bottom=150
    secondary_compass=Waypoint.new()
    secondary_compass.heading="QUÊTE SECONDAIRE"
    secondary_compass.is_secondary=true
    hud.add_child(secondary_compass)
    secondary_compass.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    secondary_compass.offset_left=-245;secondary_compass.offset_right=-21
    secondary_compass.offset_top=76;secondary_compass.offset_bottom=212
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        var touch:=CanvasLayer.new()
        touch.layer=5
        add_child(touch)
        mobile_controls=Controls.new()
        touch.add_child(mobile_controls)
    _say("John, libère les cinq créatures et aide le Père Noël.")

func _refresh_quest() -> void:
    if status_label==null: return
    life_label.text=L10n.display("JOHN • Niv. %d • XP %d • Créatures %d/5 • Vie %d/%d"%[hero_level(),xp,freed.size(),life,max_health()])
    if is_instance_valid(player):region_label.text=L10n.display(_district())
    status_label.text=L10n.display("Mission secondaire : %d / 3 cadeaux"%quest.collected.size())
    if quest.state=="completed":status_label.text=L10n.display("✓ Mission des trois cadeaux accomplie")
    elif quest.state=="available":status_label.text=L10n.display("Parle au Père Noël")
    if is_instance_valid(boss):
        boss_label.text=L10n.display("Ours en peluche • %d / %d PV • Phase %d"%[boss.hp,Boss.MAX_HP,boss.phase])
        boss_bar.value=boss.hp
        boss_label.visible=boss.unlocked and not boss_defeated
        boss_bar.visible=boss_label.visible


func _quest_changed(_count:int,_state:String) -> void:
    _refresh_quest()
    _save_quest()

func _say(message:String) -> void:
    if message_label!=null:message_label.text=L10n.display(message)
    notice_time=4.0

func _on_actor(id:String) -> void:
    if id=="pere_noel":
        var before:String=quest.state
        var line:String=quest.talk()
        _say(line)
        var after:=Callable()
        if before!="completed" and quest.state=="completed":after=_departure
        film.play("quest",actors[-1],after,line)
    else:
        if id in freed:_say(str(Profiles.ITEMS[id].description));return
        if id not in defeated:_say("Vaincs d’abord le gardien humain.");return
        freed.append(id)
        for a in actors:
            if a.name==id:
                a.profile.speed=float(a.get_meta("original_speed"))
                var seal=a.get_node_or_null("Sceau")
                if seal!=null:seal.queue_free()
        var old_level:=hero_level()
        _sync_progress()
        if hero_level()>old_level:life=max_health()
        _say(str(Profiles.ITEMS[id].nom)+" libéré !")
        if freed.size()==5 and not boss_defeated:
            boss.set_unlocked(true)
            _say("John, les cinq créatures sont libres ! Affronte le boss dans la salle des machines.")
        _save_quest()
        _refresh_quest()
        var rescued_actor:=get_node_or_null(NodePath(id)) as Node3D
        if rescued_actor!=null:film.play("rescue",rescued_actor)

func _nearest() -> Node3D:
    if _in_gate_zone(portal):return portal
    if _in_gate_zone(return_portal):return return_portal
    var found:Node3D=null
    var distance:=2.5
    for a in actors:
        var d:=player.global_position.distance_to(a.global_position)
        if d<distance:found=a;distance=d
    for c in candy_nodes.values():
        if not c.visible:continue
        var d:float=player.global_position.distance_to(c.global_position)
        if d<distance:found=c;distance=d
    if portal.global_position.distance_to(player.global_position)<distance:
        found=portal
        distance=portal.global_position.distance_to(player.global_position)
    if return_portal.global_position.distance_to(player.global_position)<distance:found=return_portal
    return found

func interact() -> void:
    if not replay.is_empty():return
    if leaving or film.active or departure_active:return
    var n:=_nearest()
    if n==null:return
    if n==portal:
        if boss_defeated:_complete_chapter()
        elif freed.size()<5:_say("Libère les cinq créatures pour défier le boss.")
        else:_say("Vaincs le boss pour ouvrir ce portail.")
    elif n==return_portal:
        _return_to_station()
    elif n.has_meta("candy"):
        var id:String=n.get_meta("candy")
        if quest.collect(id):
            player.play_interaction("pickup",n.global_position)
            AudioDirector.effect(n,"pickup")
            n.hide()
            _say(str(n.get_meta("title"))+" récupéré !")
        elif quest.state=="available":_say("Parle d’abord au Père Noël.")
    else:
        player.play_interaction("talk",n.global_position)
        n.interact()

func attack() -> void:
    if not replay.is_empty():return
    if leaving or film.active or departure_active:return
    if attack_timer>0:return
    attack_timer=.65
    if boss.in_range(player.global_position):
        player.play_attack(boss.global_position)
        if boss.receive_hit(hero_damage()):AudioDirector.effect(boss,"hit")
        _refresh_quest()
        return
    var g:=_near_guard()
    if g.is_empty():
        player.play_attack(player.global_position+player.camera_basis()*Vector3.FORWARD*2.0)
        return
    player.play_attack(g.body.global_position)
    AudioDirector.effect(g.body,"hit")
    g.hp=int(g.hp)-hero_damage()
    if int(g.hp)<=0:
        defeated.append(str(g.id))
        g.body.queue_free()
        _say("Gardien vaincu. Approche la créature pour la libérer !")
        _save_quest()
    else:
        _say("Gardien : %d PV"%int(g.hp))

func _physics_process(delta:float) -> void:
    if not replay.is_empty():return
    if leaving or film.active or departure_active:return
    if is_instance_valid(player) and completion_layer==null and not departure_active:
        hurt_cooldown=maxf(0,hurt_cooldown-delta)
        _guard_tick(delta)
        boss.tick(delta,player)
        _tick_residents(delta)

func _process(delta:float) -> void:
    if not replay.is_empty():return
    if leaving or film.active or departure_active:return
    if not is_instance_valid(player) or completion_layer!=null or leaving or departure_active:return
    if Input.is_action_just_pressed("interact"):interact()
    if Input.is_action_just_pressed("attack"):attack()
    attack_timer=maxf(0,attack_timer-delta)
    _refresh_quest()
    target=_nearest()
    if mobile_controls!=null:
        mobile_controls.set_interaction("PORTAIL" if target==portal or target==return_portal else ("ATTRAPER" if target!=null and target.has_meta("candy") else "PARLER"),target!=null)
        mobile_controls.set_attack_ready((boss.in_range(player.global_position) or not _near_guard().is_empty()) and attack_timer<=0)
        if mobile_controls.consume_interact():interact()
        if mobile_controls.consume_attack() or (mobile_controls.held("attack") and attack_timer<=0.0):attack()
    if film.active or leaving or departure_active:return
    if target!=null:objective_label.text=L10n.display("À proximité : "+str(target.get_meta("title")))
    else:
        var goal:=_main_objective()
        if goal!=null:objective_label.text=L10n.display("Objectif : %s · %d m"%[str(goal.get_meta("title","Ours en peluche")),roundi(player.position.distance_to(goal.position))])
        elif chapter_complete:objective_label.text=L10n.display("Chapitre terminé — exploration libre")
    _update_compasses()
    _check_portals()
    if leaving or completion_layer!=null:return
    notice_time=maxf(0,notice_time-delta)
    if notice_time==0.0 and message_label!=null:
        if boss_defeated:message_label.text=L10n.display("Avance ou touche PORTAIL pour passer au chapitre %d."%(CHAPTER+1))
        elif target==return_portal:message_label.text=L10n.display("PORTAIL pour revenir au chapitre %d."%(CHAPTER-1))
        else:message_label.text=L10n.display("Évite les zones rouges du boss." if boss.unlocked and not boss_defeated else "Explore l’usine du Père Noël.")
    save_timer+=delta
    if save_timer>12.0:save_timer=0;_save_quest()

func _save_quest(exact:bool=false) -> bool:
    if not replay.is_empty():return true
    var cfg:=ConfigFile.new()
    cfg.set_value("quest","data",quest.save_data())
    cfg.set_value("rescue","freed",freed)
    cfg.set_value("rescue","defeated",defeated)
    cfg.set_value("boss","defeated",boss_defeated)
    cfg.set_value("chapter","completed",chapter_complete)
    cfg.set_value("chapter","intro_seen",intro_seen)
    cfg.set_value("chapter","outro_seen",outro_seen)
    cfg.set_value("campaign","active",campaign_active)
    if is_instance_valid(player):cfg.set_value("john","position",player.position)
    if exact:Checkpoint.capture(cfg,player,CHAPTER,{"life":life,"boss_hp":boss.hp})
    if (Checkpoint.atomic_save(cfg,SAVE) if exact else cfg.save(SAVE))!=OK:
        _say("Sauvegarde impossible. Vérifie l’espace libre et réessaie.")
        return false
    _sync_progress()
    return true

func _load_quest() -> void:
    var cfg:=ConfigFile.new()
    if cfg.load(SAVE)==OK:
        quest.load_data(cfg.get_value("quest","data",{}))
        freed.assign(cfg.get_value("rescue","freed",[]))
        defeated.assign(cfg.get_value("rescue","defeated",[]))
        boss_defeated=bool(cfg.get_value("boss","defeated",false))
        chapter_complete=boss_defeated and bool(cfg.get_value("chapter","completed",false))
        campaign_active=bool(cfg.get_value("campaign","active",false))
        intro_seen=bool(cfg.get_value("chapter","intro_seen",not freed.is_empty() or boss_defeated or quest.state!="available"))
        outro_seen=bool(cfg.get_value("chapter","outro_seen",false))
        saved_position=cfg.get_value("john","position",Vector3.INF)

func _leave() -> void:
    if leaving or film.active or departure_active:return
    if save_and_quit():get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _make_boss():
    boss=Boss.new()
    boss.name="BossChapitre9"
    add_child(boss)
    boss.set_meta("title","Ours en peluche")
    boss.set_unlocked(freed.size()==5)
    boss.restore(boss_defeated)
    boss.damage_player.connect(_damage_player)
    boss.conquered.connect(_boss_won)

func _make_portal():
    return_portal=PortalScript.new()
    world.add_child(return_portal)
    return_portal.position=Vector3(0,0,71)
    return_portal.set_meta("title","Retour • Le royaume des bonbons")
    return_portal.set_open(true)
    _nameplate(return_portal,"Retour • chapitre 8",6.4)
    portal=PortalScript.new()
    world.add_child(portal)
    portal.position=Vector3(0,0,-65)
    portal.set_meta("title","Portail du chapitre 10")
    portal.set_open(boss_defeated)
    _nameplate(portal,"Chapitre 10",6.4)

func _check_portals():
    if leaving or film.active or departure_active:return
    if leaving or completion_layer!=null:return
    var back:=player.position-return_portal.position
    if absf(back.x)<2.8 and back.y>-.6 and back.y<4.6 and back.z<-.22 and back.z>-3.6:return_armed=true
    if absf(back.x)>3.4 or absf(back.z)>5.0:return_armed=false
    if return_armed and prev_z<return_portal.position.z+.08 and player.position.z>=return_portal.position.z+.08 and absf(back.x)<2.65 and back.y>-.6 and back.y<4.6:
        _return_to_station()
        return
    var forward:=player.position-portal.position
    if boss_defeated:
        if absf(forward.x)<2.8 and forward.y>-.6 and forward.y<4.6 and forward.z>.22 and forward.z<3.6:exit_armed=true
        if absf(forward.x)>3.4 or absf(forward.z)>5.0:exit_armed=false
        if exit_armed and prev_z>portal.position.z-.08 and player.position.z<=portal.position.z-.08 and absf(forward.x)<2.65 and forward.y>-.6 and forward.y<4.6:
            _complete_chapter()
    prev_z=player.position.z

func _in_gate_zone(gate:Node3D)->bool:
    var offset:=player.position-gate.position
    return absf(offset.x)<2.8 and absf(offset.z)<3.9 and offset.y>-.65 and offset.y<4.6

func _return_to_station():
    if leaving or film.active:return
    if not campaign_active:
        _say("Retour disponible dans la campagne.")
        return
    _request_travel(CHAPTER-1)

func _request_travel(destination:int):
    if not _save_quest():return
    leaving=true
    player.velocity=Vector3.ZERO
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    if is_instance_valid(mobile_controls):mobile_controls.clear_all()
    _travel.call_deferred(destination)

func _travel(destination:int):
    if Campaign.travel(self,destination):return
    leaving=false
    player.set_physics_process(true)
    player.set_process_unhandled_input(true)
    _say("Le passage a échoué. Ta progression est conservée. Réessaie.")

func _damage_player():
    if hurt_cooldown>0 or chapter_complete:return
    hurt_cooldown=.85
    AudioDirector.effect(player,"hit")
    life=maxi(0,life-1)
    if life==0:
        life=max_health()
        player.position=Vector3(0,.15,67)
        player.velocity=Vector3.ZERO
        if is_instance_valid(boss):boss.reset_fight()
        _say("John a repris des forces à l’entrée. Les créatures libérées restent sauvées.")
        _save_quest()

func _boss_won():
    boss_defeated=true
    portal.set_open(true)
    _say("John a vaincu l’Ours en peluche !")
    _save_quest()

func _main_objective()->Node3D:
    if boss_defeated:return portal
    if freed.size()==5:return boss
    var best:Node3D
    var distance:=INF
    for g in guards:
        if g.hp<=0 or not is_instance_valid(g.body):continue
        var d:float=g.body.position.distance_to(player.position)
        if d<distance:best=g.body;distance=d
    for a in actors:
        if str(a.name) not in defeated or str(a.name) in freed:continue
        var d:float=a.position.distance_to(player.position)
        if d<distance:best=a;distance=d
    return best

func _complete_chapter():
    if not boss_defeated or leaving or film.active or not replay.is_empty():return
    if not outro_seen:film.play("outro",null,_after_outro)
    else:_after_outro()

func _after_outro():
    chapter_complete=true
    outro_seen=true
    if not _save_quest():return
    _request_travel(CHAPTER+1)

func _sync_progress():
    if not replay.is_empty():return
    if campaign_active:xp=Campaign.sync(CHAPTER,freed,defeated,quest.state=="completed",boss_defeated,chapter_complete)
    else:xp=maxi(xp,freed.size()*100)

func hero_level()->int:
    return 1+int(xp/200)

func max_health()->int:
    return 5+mini(6,hero_level()-1)

func hero_damage()->int:
    return 1+mini(3,int((hero_level()-1)/3))

func _district()->String:
    var p:=player.position
    if p.z<-36:return "Machines magiques et quai du traîneau"
    if p.z>40:return "Bureau du Père Noël"
    if p.z>10:return "Atelier des jouets"
    if p.x<0:return "Entrepôt de cadeaux"
    return "Emballage et stockage"

func _secondary_target()->Node3D:
    if quest.state=="completed":return null
    if quest.state=="available" or quest.collected.size()==3:return actors[-1]
    var best:Node3D
    var distance:=INF
    for candy in candy_nodes.values():
        if not candy.visible:continue
        var d:float=player.position.distance_to(candy.position)
        if d<distance:best=candy;distance=d
    return best

func _update_compasses():
    var goal:=_main_objective()
    if is_instance_valid(goal):
        var diff:=goal.position-player.position
        primary_compass.update_target(player.camera_basis().inverse()*diff,diff.length(),str(goal.get_meta("title","Boss")),Color("#7feec4"))
    else:primary_compass.hide()
    var side:=_secondary_target()
    if is_instance_valid(side):
        var diff:=side.position-player.position
        secondary_compass.update_target(player.camera_basis().inverse()*diff,diff.length(),str(side.get_meta("title","Père Noël")),Color("#dba5ff"))
    else:secondary_compass.hide()

func _make_seal(actor:Node3D,height:float):
    var seal:=MeshInstance3D.new()
    seal.name="Sceau"
    var ring:=TorusMesh.new()
    ring.inner_radius=maxf(.6,height*.55)
    ring.outer_radius=ring.inner_radius+.12
    seal.mesh=ring
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color("#b86cff")
    mat.emission_enabled=true
    mat.emission=Color("#a844e9")
    seal.material_override=mat
    seal.position.y=.09
    actor.add_child(seal)

func _make_residents():
    pass
func _tick_residents(delta:float):
    conveyor_clock+=delta
    for i in range(packages.size()):
        var parcel:Node3D=packages[i]
        parcel.position.z=-20+fposmod(conveyor_clock*1.6+i*2.6,18.0)




func can_save_and_quit()->bool:
    return replay.is_empty() and not leaving and not film.active and not departure_active and completion_layer==null and is_instance_valid(player)

func save_and_quit()->bool:
    if not can_save_and_quit():return false
    campaign_active=true
    return _save_quest(true)

func _restore_manual_checkpoint()->void:
    var data:=Checkpoint.restore(SAVE,CHAPTER,player)
    if data.is_empty():return
    life=clampi(int(data.get("life",max_health())),1,max_health())
    if not boss_defeated and is_instance_valid(boss):boss.hp=clampi(int(data.get("boss_hp",boss.hp)),1,Boss.MAX_HP)
