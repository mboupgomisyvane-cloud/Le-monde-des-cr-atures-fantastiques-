extends Node3D
## Chapter 8 campaign episode; legacy save filename retained.
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Quality=preload("res://scripts/visual_quality.gd")
const CandyGround=preload("res://shaders/candy_ground.gdshader")
const Player=preload("res://scripts/player.gd")
const Controls=preload("res://scripts/touch_controls.gd")
const Creature=preload("res://scripts/ch8_creature.gd")
const Quest=preload("res://scripts/ch8_quest.gd")
const Boss=preload("res://scripts/ch8_boss.gd")
const Profiles=preload("res://scripts/ch8_profiles.gd")
const ASSETS="res://assets/ch8/"
const SAVE="user://chapter8_preview.cfg"
const CANDIES=["CH8-Bonbon-Magique-Etoile.glb","CH8-Bonbon-Magique-Rubis.glb","CH8-Bonbon-Magique-Saphir.glb"]
const CANDY_NAMES=["Bonbon étoilé","Bonbon rubis","Bonbon saphir"]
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
var portal_ring:MeshInstance3D
var boss_label:Label
var boss_bar:ProgressBar
var completion_layer:CanvasLayer
var hurt_cooldown:=0.0
var saved_position:=Vector3.INF

func _ready() -> void:
    world=Node3D.new()
    world.name="Royaume"
    add_child(world)
    add_child(quest)
    _load_quest()
    _make_world()
    _make_player()
    _make_creatures()
    _make_candies()
    _make_boss()
    _make_portal()
    _make_ui()
    if saved_position.is_finite() and absf(saved_position.x)<47 and absf(saved_position.z)<74:
        player.position=saved_position
    if chapter_complete:_say("John a terminé ce chapitre. Tu peux encore explorer.")
    elif boss_defeated:_say("John, franchis le portail du château !")
    quest.changed.connect(_quest_changed)
    _refresh_quest()

func _material(color:Color) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.roughness=.76
    Quality.detail_material(m,"candy_stone")
    return m

func _box(p:Vector3,size:Vector3,color:Color,collision:bool=false) -> Node3D:
    var n:Node3D=StaticBody3D.new() if collision else Node3D.new()
    world.add_child(n)
    n.position=p
    var mesh:=MeshInstance3D.new()
    var box:=BoxMesh.new()
    box.size=size
    mesh.mesh=box
    if size.y<=1.0 and size.x>5.0 and size.z>15.0:
        var floor_material:=ShaderMaterial.new()
        floor_material.shader=CandyGround
        floor_material.set_shader_parameter("base_color",color)
        floor_material.set_shader_parameter("chocolate",size.x<9.0)
        mesh.material_override=floor_material
        mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    else:mesh.material_override=_material(color)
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
    e.background_mode=Environment.BG_SKY
    e.sky=Sky.new()
    var sky:=ProceduralSkyMaterial.new()
    sky.sky_top_color=Color("#7198d5")
    sky.sky_horizon_color=Color("#ffd5da")
    sky.ground_bottom_color=Color("#98577e")
    sky.ground_horizon_color=Color("#df9fbd")
    e.sky.sky_material=sky
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#ffe7f1")
    e.ambient_light_energy=.90
    e.fog_enabled=true
    e.fog_light_color=Color("#f0c1db")
    e.fog_density=.0019
    env.environment=e
    add_child(env)
    var light:=DirectionalLight3D.new()
    light.rotation_degrees=Vector3(-42,-35,0)
    light.light_color=Color("#fff0d3")
    light.light_energy=1.28
    light.shadow_enabled=true
    light.directional_shadow_max_distance=50.0
    add_child(light)
    Quality.light_environment(e,light,8)
    _box(Vector3(0,-.55,0),Vector3(98,1,152),Color("#d4a0b7"),true)
    _box(Vector3(0,-.035,0),Vector3(10,.065,146),Color("#f9d5a5"))
    # The chocolate river runs north/south, with a licorice bridge at its midpoint.
    _box(Vector3(-25,-.016,0),Vector3(7,.027,142),Color("#683a30"))
    for i in range(10):
        _prop("CH8-Riviere-Chocolat.glb",Vector3(-25,-.06,-63.0+i*14),2.3,false,0,9,14)
    var bridge:=_prop("CH8-Pont-Reglisse.glb",Vector3(-25,0,0),2.5,false,PI/2)
    for m in bridge.find_children("*","MeshInstance3D",true,false):
        if m.mesh!=null: m.create_trimesh_collision()
    for i in range(6):
        _prop("CH8-Montagnes-Bonbons.glb",Vector3(-43 if i%2==0 else 43,0,-55.0+(i/2)*45),18.0,true)
    for i in range(8):
        _prop("CH8-Nuages-Barbe-a-Papa.glb",Vector3(-32+i*9,13+float(i%3)*3,-50+(i%4)*30),3.7)
    _prop("CH8-Chateau-Bonbons.glb",Vector3(0,0,-61),14.0,true)
    _prop("CH8-Cascade-Caramel-Vivant.glb",Vector3(-34,0,-43),7.0,true)
    _prop("CH8-Manege-Biscuit-Vivant.glb",Vector3(20,0,9),5.5,true)
    _prop("CH8-Kiosque-Caramel-Vivant.glb",Vector3(17,0,38),4.6,true)
    _prop("CH8-Moulin-Caramel-Vivant.glb",Vector3(-13,0,-35),6.0,true)
    _prop("CH8-Coffre-Chocolat-Vivant.glb",Vector3(12,0,-44),1.55,true)
    _prop("CH8-Fontaine-Gateau-Vivant.glb",Vector3(0,0,26),3.1,true)
    for z in [55.0,12.0,-17.0,-36.0]:
        _prop("CH8-Maison-Pain-Epices.glb",Vector3(24,0,z),6.0,true)
    for i in range(7):
        var z:=58.0-i*17.0
        for x in [-12.0,12.0]:
            _prop("CH8-Arbres-Sucettes.glb",Vector3(x,0,z),6.1)
            _prop("CH8-Lampadaire-Menthe-Vivant.glb",Vector3(x*.48,0,z-4),3.1)
            _prop("CH8-Fleurs-Dragées-Vivant.glb",Vector3(x*.78,0,z-7),.9)
    for i in range(6):
        _prop("CH8-Cloture-Guimauve-Vivant.glb",Vector3(32,0,-50+i*18),1.7)
    # Prevent players from falling off the preview map, without blocking its paths.
    for x in [-48.0,48.0]: _box(Vector3(x,1,0),Vector3(1,2.1,151),Color("#bb8baa"),true)
    for z in [-75.0,75.0]: _box(Vector3(0,1,z),Vector3(98,2.1,1),Color("#bb8baa"),true)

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
    Wardrobe.apply(hero,8)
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
    var ids=["dragon_fraise","serpent_reglisse","lapin_guimauve","papillon_sucette","tortue_chocolat","patissier_magique"]
    var locations=[Vector3(10,1.0,-30),Vector3(13,.1,-5),Vector3(-9,.08,34),Vector3(14,1.0,19),Vector3(-22,.25,7),Vector3(-5,.08,50)]
    var heights=[2.5,1.0,1.25,1.2,1.40,1.8]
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
        _nameplate(actor,profile.nom,float(heights[i])+0.35)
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
    guards.append({"body":body,"model":model,"home":pos,"id":id,"hp":3,"timer":0.0})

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
    label.text=title
    label.position.y=height
    label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size=42
    label.outline_size=10
    label.pixel_size=.007
    label.visibility_range_end=32.0
    n.add_child(label)

func _make_candies() -> void:
    var positions=[Vector3(-12,.25,13),Vector3(25,.25,-12),Vector3(-13,.25,-48)]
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
    title.text="CHAPITRE 8 • ROYAUME DES BONBONS"
    title.add_theme_font_size_override("font_size",23)
    column.add_child(title)
    life_label=Label.new()
    column.add_child(life_label)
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
    back.text="Accueil"
    back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    back.offset_left=-130
    back.offset_right=-16
    back.offset_top=14
    back.offset_bottom=64
    hud.add_child(back)
    back.pressed.connect(_leave)
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        var touch:=CanvasLayer.new()
        touch.layer=5
        add_child(touch)
        mobile_controls=Controls.new()
        touch.add_child(mobile_controls)
    _say("John, libère les cinq créatures et aide le pâtissier.")

func _refresh_quest() -> void:
    if status_label==null: return
    life_label.text="JOHN  •  Créatures : %d / 5   •   Vie : %d / 5"%[freed.size(),life]
    status_label.text="Mission secondaire : %d / 3 bonbons"%quest.collected.size()
    if quest.state=="completed":status_label.text="✓ Mission des trois bonbons accomplie"
    elif quest.state=="available":status_label.text="Parle au pâtissier magique"
    if is_instance_valid(boss):
        boss_label.text="Boss du royaume • %d / %d PV • Phase %d"%[boss.hp,Boss.MAX_HP,boss.phase]
        boss_bar.value=boss.hp
        boss_label.visible=boss.unlocked and not boss_defeated
        boss_bar.visible=boss_label.visible


func _quest_changed(_count:int,_state:String) -> void:
    _refresh_quest()
    _save_quest()

func _say(message:String) -> void:
    if message_label!=null:message_label.text=message
    notice_time=4.0

func _on_actor(id:String) -> void:
    if id=="patissier_magique":_say(quest.talk())
    else:
        if id in freed:_say(str(Profiles.ITEMS[id].description));return
        if id not in defeated:_say("Vaincs d’abord le gardien humain.");return
        freed.append(id)
        for a in actors:
            if a.name==id:a.profile.speed=float(a.get_meta("original_speed"))
        _say(str(Profiles.ITEMS[id].nom)+" libéré !")
        if freed.size()==5 and not boss_defeated:
            boss.set_unlocked(true)
            _say("John, les cinq créatures sont libres ! Affronte le boss au château.")
        _save_quest()
        _refresh_quest()

func _nearest() -> Node3D:
    var found:Node3D=null
    var distance:=2.5
    for a in actors:
        var d:=player.global_position.distance_to(a.global_position)
        if d<distance:found=a;distance=d
    for c in candy_nodes.values():
        if not c.visible:continue
        var d:float=player.global_position.distance_to(c.global_position)
        if d<distance:found=c;distance=d
    if boss_defeated and not chapter_complete and portal.global_position.distance_to(player.global_position)<distance:
        found=portal
    return found

func interact() -> void:
    var n:=_nearest()
    if n==null:return
    if n==portal:
        _complete_chapter()
    elif n.has_meta("candy"):
        var id:String=n.get_meta("candy")
        if quest.collect(id):
            n.hide()
            _say(str(n.get_meta("title"))+" récupéré !")
        elif quest.state=="available":_say("Parle d’abord au pâtissier.")
    else:n.interact()

func attack() -> void:
    if attack_timer>0:return
    attack_timer=.65
    if boss.in_range(player.global_position):
        player.play_attack(boss.global_position)
        boss.receive_hit()
        _refresh_quest()
        return
    var g:=_near_guard()
    if g.is_empty():
        player.play_attack(player.global_position+player.camera_basis()*Vector3.FORWARD*2.0)
        return
    player.play_attack(g.body.global_position)
    g.hp=int(g.hp)-1
    if int(g.hp)<=0:
        defeated.append(str(g.id))
        g.body.queue_free()
        _say("Gardien vaincu. Approche la créature pour la libérer !")
        _save_quest()
    else:
        _say("Gardien : %d PV"%int(g.hp))

func _physics_process(delta:float) -> void:
    if is_instance_valid(player) and completion_layer==null:
        hurt_cooldown=maxf(0,hurt_cooldown-delta)
        _guard_tick(delta)
        boss.tick(delta,player)

func _process(delta:float) -> void:
    if not is_instance_valid(player) or completion_layer!=null:return
    if Input.is_action_just_pressed("interact"):interact()
    if Input.is_action_just_pressed("attack"):attack()
    attack_timer=maxf(0,attack_timer-delta)
    _refresh_quest()
    target=_nearest()
    if mobile_controls!=null:
        mobile_controls.set_interaction("PORTAIL" if target==portal else ("ATTRAPER" if target!=null and target.has_meta("candy") else "PARLER"),target!=null)
        mobile_controls.set_attack_ready((boss.in_range(player.global_position) or not _near_guard().is_empty()) and attack_timer<=0)
        if mobile_controls.consume_interact():interact()
        if mobile_controls.consume_attack():attack()
    if target!=null:objective_label.text="À proximité : "+str(target.get_meta("title"))
    else:
        var goal:=_main_objective()
        if goal!=null:objective_label.text="Objectif : %s · %d m"%[str(goal.get_meta("title","Boss du royaume")),roundi(player.position.distance_to(goal.position))]
        elif chapter_complete:objective_label.text="Chapitre terminé — exploration libre"
    notice_time=maxf(0,notice_time-delta)
    if notice_time==0.0 and message_label!=null:message_label.text="Évite les zones rouges du boss." if boss.unlocked and not boss_defeated else "Explore le Royaume des Bonbons."
    save_timer+=delta
    if save_timer>12.0:save_timer=0;_save_quest()

func _save_quest() -> void:
    var cfg:=ConfigFile.new()
    cfg.set_value("quest","data",quest.save_data())
    cfg.set_value("rescue","freed",freed)
    cfg.set_value("rescue","defeated",defeated)
    cfg.set_value("boss","defeated",boss_defeated)
    cfg.set_value("chapter","completed",chapter_complete)
    cfg.set_value("campaign","active",campaign_active)
    if is_instance_valid(player):cfg.set_value("john","position",player.position)
    cfg.save(SAVE)

func _load_quest() -> void:
    var cfg:=ConfigFile.new()
    if cfg.load(SAVE)==OK:
        quest.load_data(cfg.get_value("quest","data",{}))
        freed.assign(cfg.get_value("rescue","freed",[]))
        defeated.assign(cfg.get_value("rescue","defeated",[]))
        boss_defeated=bool(cfg.get_value("boss","defeated",false))
        chapter_complete=boss_defeated and bool(cfg.get_value("chapter","completed",false))
        campaign_active=bool(cfg.get_value("campaign","active",false))
        saved_position=cfg.get_value("john","position",Vector3.INF)

func _leave() -> void:
    _save_quest()
    get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _make_boss():
    boss=Boss.new()
    boss.name="BossChapitre8"
    add_child(boss)
    boss.set_meta("title","Boss du royaume")
    boss.set_unlocked(freed.size()==5)
    boss.restore(boss_defeated)
    boss.damage_player.connect(_damage_player)
    boss.conquered.connect(_boss_won)

func _make_portal():
    portal=Node3D.new()
    portal.name="PortailChapitre9"
    world.add_child(portal)
    portal.position=Vector3(6,0,-49)
    portal.set_meta("title","Portail du chapitre 9")
    portal_ring=MeshInstance3D.new()
    var ring:=TorusMesh.new()
    ring.inner_radius=1.12
    ring.outer_radius=1.5
    portal_ring.mesh=ring
    portal_ring.rotation.x=PI/2
    portal_ring.position.y=1.55
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=Color("#77e9ed")
    mat.metallic=.55
    mat.roughness=.25
    mat.emission_enabled=true
    mat.emission=Color("#45abef")
    portal_ring.material_override=mat
    portal.add_child(portal_ring)
    _nameplate(portal,"Portail du chapitre 9",3.25)
    portal.visible=boss_defeated

func _damage_player():
    if hurt_cooldown>0 or chapter_complete:return
    hurt_cooldown=.85
    life=maxi(0,life-1)
    if life==0:
        life=5
        player.position=Vector3(0,.15,67)
        player.velocity=Vector3.ZERO
        if is_instance_valid(boss):boss.reset_fight()
        _say("John a repris des forces à l’entrée. Les créatures libérées restent sauvées.")
        _save_quest()

func _boss_won():
    boss_defeated=true
    portal.show()
    _say("John a vaincu le boss ! Le portail du chapitre 9 est ouvert.")
    _save_quest()

func _main_objective()->Node3D:
    if chapter_complete:return null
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
    if not boss_defeated or chapter_complete:return
    chapter_complete=true
    _save_quest()
    player.velocity=Vector3.ZERO
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    if is_instance_valid(mobile_controls):mobile_controls.hide();mobile_controls.clear_all()
    completion_layer=CanvasLayer.new()
    completion_layer.layer=12
    add_child(completion_layer)
    var center:=CenterContainer.new()
    completion_layer.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel:=PanelContainer.new()
    var style:=StyleBoxFlat.new()
    style.bg_color=Color("#301c40f5")
    style.set_corner_radius_all(18)
    style.content_margin_left=32
    style.content_margin_right=32
    style.content_margin_top=24
    style.content_margin_bottom=24
    panel.add_theme_stylebox_override("panel",style)
    center.add_child(panel)
    var column:=VBoxContainer.new()
    column.add_theme_constant_override("separation",16)
    panel.add_child(column)
    var title:=Label.new()
    title.text="CHAPITRE 8 TERMINÉ"
    title.add_theme_font_size_override("font_size",32)
    column.add_child(title)
    var detail:=Label.new()
    detail.text="John a libéré les cinq créatures et vaincu le boss.
Chapitre 9 : à venir."
    column.add_child(detail)
    var explore:=Button.new()
    explore.text="Continuer à explorer"
    explore.custom_minimum_size.y=52
    column.add_child(explore)
    explore.pressed.connect(func():
        completion_layer.queue_free()
        completion_layer=null
        player.set_physics_process(true)
        player.set_process_unhandled_input(true)
        if is_instance_valid(mobile_controls):mobile_controls.show()
        else:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED)
    var back:=Button.new()
    back.text="Retour à l’accueil"
    back.custom_minimum_size.y=52
    column.add_child(back)
    back.pressed.connect(_leave)
