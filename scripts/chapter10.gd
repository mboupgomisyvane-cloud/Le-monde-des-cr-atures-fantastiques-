extends Node3D
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
## Chapitre 10 — Le Sanctuaire de cristal
const Archive=preload("res://scripts/cinema_archive.gd")
var replay:Dictionary={}
const Campaign=preload("res://scripts/late_campaign.gd")
const BonusWords=preload("res://scripts/bonus_text.gd")
const PortalScript=preload("res://scripts/portal.gd")
const Waypoint=preload("res://scripts/waypoint.gd")
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Quality=preload("res://scripts/visual_quality.gd")
const Player=preload("res://scripts/player.gd")
const Controls=preload("res://scripts/touch_controls.gd")
const Creature=preload("res://scripts/ch8_creature.gd")
const Quest=preload("res://scripts/ch10_quest.gd")
const Boss=preload("res://scripts/ch10_boss.gd")
const Sanctuary=preload("res://scripts/ch10_sanctuary.gd")
const ASSETS="res://assets/ch10/"
const SAVE="user://chapter10.cfg"
const ENTRY=Vector3(0,.15,62)
const IDS=["crocodile_cristal","gorille_cristal","panthere_cristal","elephant_cristal","pieuvre_cristal","pnj_ch10"]
const TITLES=["Crocodile cristallisé","Gorille cristallisé","Panthère cristallisée","Éléphant cristallisé","Pieuvre cristallisée","Maître Sélian"]
const HOMES=[Vector3(12,.05,38),Vector3(-12,.05,23),Vector3(-12,.05,-2),Vector3(12,.05,-20),Vector3(14,.14,11),Vector3(-5,.05,55)]
const HEIGHTS=[1.43,2.1,1.37,2.92,1.42,1.83]
const SPEEDS=[1.13,0.,0.,.72,.88,0.]
const THANKS=["Le dragon tient sa force du Tisseur.","Quand le sol rougit, saute pour esquiver.","Attaque juste après son coup.","L’aurore protège ceux qui aident Sélian.","Les éclats flottent au-dessus du sol."]
var film=preload("res://scripts/late_films.gd").new()
var quest=Quest.new()
var world=Sanctuary.new()
var player:CharacterBody3D
var mobile_controls:Control
var actors:Array[Node3D]=[]
var shards:Dictionary={}
var status_label:Label
var message_label:Label
var objective_label:Label
var life_label:Label
var region_label:Label
var boss_label:Label
var boss_bar:ProgressBar
var primary_compass:Control
var secondary_compass:Control
var notice_time:=0.0
var guards:Array[Dictionary]=[]
var freed:Array[String]=[]
var defeated:Array[String]=[]
var attack_timer:=0.0
var interaction_timer:=0.0
var life:=5
var save_timer:=0.0
var boss:CharacterBody3D
var stage:=0
var boss_defeated:=false
var chapter_complete:=false
# Persist each film independently; an interrupted finale resumes at the missing film.
var ending_outro_seen:=false
var ending_finale_seen:=false
var ending_chain:=false
var intro_seen:=false
var campaign_active:=true
var portal:Node3D
var return_portal:Node3D
var leaving:=false
var xp:=0
var hurt_cooldown:=0.0
var saved_position:=Vector3.INF
var shield:=false
var elapsed:=0.

func _ready():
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
            stage=0
        else:
            freed.assign(replay.rescued)
            defeated.assign(freed)
            boss_defeated=true
            if bool(replay.side_done):quest.load_data({"state":"completed","collected":Quest.IDS})
            stage=2
        saved_position=Vector3.INF
    life=max_health()
    world.name="Sanctuaire"
    add_child(world)
    _make_player()
    _make_creatures()
    _make_shards()
    _make_boss()
    _make_portal()
    _make_ui()
    var origin:=Campaign.from_chapter(self) if replay.is_empty() else 0
    if replay.is_empty() and origin!=9 and saved_position.is_finite() and absf(saved_position.x)<35 and saved_position.z>-73 and saved_position.z<68 and saved_position.y>=-.2 and saved_position.y<4:
        player.position=saved_position
    if replay.is_empty() and origin==0:_restore_manual_checkpoint()
    Quality.attach_life(world,player,10)
    AudioDirector.enter_chapter(self,10,player)
    add_child(film)
    film.setup(self,10)
    world.sunrise(1. if boss_defeated else (.63 if quest.state=="completed" else 0.),true)
    _refresh_quest()
    _update_compasses()
    if not replay.is_empty():
        _replay_film.call_deferred()
        return
    if not intro_seen and not chapter_complete:
        film.play("intro",null,_finish_intro)
    elif boss_defeated and (not ending_outro_seen or not ending_finale_seen or not chapter_complete):
        _ending.call_deferred()
    elif chapter_complete:
        _say(BonusWords.get_text(L10n.language,10))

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
    if boss_defeated and (not ending_outro_seen or not ending_finale_seen or not chapter_complete):_ending.call_deferred()

func _make_player() -> void:
    player=CharacterBody3D.new()
    player.name="Joueur"
    player.set_meta("hero_name","John")
    player.set_script(Player)
    player.position=ENTRY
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
    Wardrobe.apply(hero,10)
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


func _make_creatures():
    for i in range(IDS.size()):
        var id:String=IDS[i]
        var actor=Creature.new()
        actor.name=id
        actor.position=HOMES[i]
        add_child(actor)
        var model:=Models.attach(actor,ASSETS+id+".glb",float(HEIGHTS[i]))
        assert(model!=null,id)
        var profile={"id":id,"nom":TITLES[i],"rest":"idle","alert":"look","move":"walk","flee":"run","interact":"look","medium":"ground","speed":float(SPEEDS[i]) if id in freed else 0.,"range":3.55}
        if i==4:
            profile.medium="water"
            profile.move="swim"
            profile.rest="swim_idle"
            profile["range"]=2.65
        if i==5:
            profile.interact="wave"
            profile["range"]=0.
        actor.configure(profile,model,0.)
        actor.target=player
        actor.interacted.connect(_on_actor)
        actor.set_meta("title",TITLES[i])
        _nameplate(actor,TITLES[i],float(HEIGHTS[i])+.44)
        actor.add_to_group("ambient_fauna")
        actors.append(actor)
        if i<5 and id not in freed:
            _make_seal(actor,float(HEIGHTS[i]))
            if id not in defeated:_make_guard(id,HOMES[i]+Vector3(-3.2 if HOMES[i].x>0 else 3.2,0,2.))

func _make_shards():
    var points=[Vector3(-24,1,44),Vector3(24,1,1),Vector3(-18,1,-29)]
    for i in range(3):
        var token:=world.collectible(points[i])
        token.set_meta("title",Quest.TITLES[i])
        token.set_meta("shard",Quest.IDS[i])
        token.visible=Quest.IDS[i] not in quest.collected
        _nameplate(token,Quest.TITLES[i],1.12)
        shards[Quest.IDS[i]]=token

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
    label.pixel_size=.006
    label.visibility_range_end=18.0
    n.add_child(label)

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
    style.bg_color=Color("#0d1934df")
    style.border_color=Color("#689bb7")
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
    title.text=L10n.display("CHAPITRE 10 • SANCTUAIRE DE CRISTAL")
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
    boss_bar.max_value=boss.max_hp
    boss_bar.show_percentage=false
    boss_bar.custom_minimum_size.y=12
    var fill:=StyleBoxFlat.new()
    fill.bg_color=Color("#ef5a5a")
    fill.set_corner_radius_all(6)
    boss_bar.add_theme_stylebox_override("fill",fill)
    column.add_child(boss_bar)
    message_label=Label.new()
    message_label.add_theme_font_size_override("font_size",17)
    message_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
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
    _say("Libère les cinq créatures du sanctuaire.")


func _refresh_quest():
    life_label.text=L10n.display("JOHN • Niv. %d • XP %d • Créatures %d/5 • Vie %d/%d"%[hero_level(),xp,freed.size(),life,max_health()])
    region_label.text=L10n.display(_district())
    status_label.text=L10n.display("Éclats d’aurore • %d / 3"%quest.collected.size())
    if quest.state=="completed":status_label.text=L10n.display("✓ Les trois éclats d’aurore"+(" • Protection" if shield else ""))
    elif quest.state=="available":status_label.text=L10n.display("Parle à Maître Sélian")
    elif quest.collected.size()==3:status_label.text=L10n.display("Rapporte les éclats à Maître Sélian")
    boss_label.text=L10n.display("%s • %d / %d PV"%[boss.get_meta("title"),boss.hp,boss.max_hp])
    boss_bar.max_value=boss.max_hp
    boss_bar.value=boss.hp
    boss_label.visible=boss.unlocked and not boss_defeated
    boss_bar.visible=boss_label.visible
    var target:=_nearest()
    var goal:=_main_objective()
    if target!=null:objective_label.text=L10n.display("À proximité • "+str(target.get_meta("title")))
    elif goal!=null:objective_label.text=L10n.display("%s • %d m"%[goal.get_meta("title"),roundi(player.position.distance_to(goal.position))])
    elif chapter_complete:objective_label.text=L10n.display("Monde libéré • Exploration libre")
    if mobile_controls!=null:
        var caption:="PARLER"
        if target==portal or target==return_portal:caption="PORTAIL"
        elif target!=null and target.has_meta("shard"):caption="PRENDRE"
        elif target!=null and str(target.name) in defeated and str(target.name) not in freed:caption="LIBÉRER"
        mobile_controls.set_interaction(caption,target!=null)
        mobile_controls.set_attack_ready((boss.in_range(player.global_position) or not _near_guard().is_empty()) and attack_timer<=0)

func _say(message:String):
    message_label.text=L10n.display(message)
    notice_time=4.0

func _on_actor(id:String):
    if film.active or leaving:return
    if id=="pnj_ch10":
        var before:String=quest.state
        var line:String=quest.talk()
        if before!="completed" and quest.state=="completed":
            shield=not boss_defeated
            world.sunrise(1. if boss_defeated else .63)
            world.release(actors[-1].position)
        _save_quest()
        _refresh_quest()
        _say(line)
        film.play("quest",actors[-1],Callable(),line)
        return
    var i:=IDS.find(id)
    if i<0:return
    if id in freed:
        _say(THANKS[i])
        return
    if id not in defeated:
        _say("Vaincs le gardien pour briser le sceau.")
        return
    freed.append(id)
    var actor:=actors[i]
    actor.profile.speed=SPEEDS[i]
    var seal:=actor.get_node_or_null("Sceau")
    if seal!=null:seal.queue_free()
    world.release(actor.position)
    var old_level:=hero_level()
    if freed.size()==5:boss.set_unlocked(true)
    _save_quest()
    if hero_level()>old_level:life=max_health()
    _refresh_quest()
    _say("Le sceau a disparu !")
    film.play("rescue",actor,_after_rescue)

func _after_rescue():
    if freed.size()==5:
        _say("Affronte le dragon au pied de l’astrolabe.")
        film.play("boss",boss,Callable(),"Le dernier sceau se brise. Le dragon de cristal déploie ses ailes.")

func _nearest()->Node3D:
    for gate in [portal,return_portal]:
        var gap:Vector3=player.position-gate.position
        if absf(gap.x)<2.78 and absf(gap.z)<3.05 and gap.y<4.2:return gate
    var found:Node3D
    var nearest:=2.5
    for node in actors+shards.values():
        if not node.visible:continue
        var distance:float=node.position.distance_to(player.position)
        if distance<nearest:
            found=node
            nearest=distance
    return found

func interact():
    if not replay.is_empty():return
    if leaving or film.active or interaction_timer>0:return
    var node:=_nearest()
    if node==null:return
    interaction_timer=.3
    if node==portal:
        if boss_defeated:_ending()
        else:_say("Le Tisseur retient encore la lumière du portail.")
    elif node==return_portal:_back()
    elif node.has_meta("shard"):
        if quest.collect(node.get_meta("shard")):
            player.play_interaction("pickup",node.global_position)
            AudioDirector.effect(node,"pickup")
            node.hide()
            world.release(node.position)
            _say(str(node.get_meta("title"))+" récupéré !")
            _save_quest()
        else:_say("Parle d’abord à Maître Sélian, à l’entrée du sanctuaire.")
    else:
        player.play_interaction("talk",node.global_position)
        node.interact()

func attack() -> void:
    if not replay.is_empty():return
    if attack_timer>0 or film.active or leaving:return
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


func _physics_process(delta:float):
    if not replay.is_empty():return
    if leaving or film.active or ending_chain:return
    hurt_cooldown=maxf(0,hurt_cooldown-delta)
    _guard_tick(delta)
    boss.tick(delta,player)

func _process(delta:float):
    if not replay.is_empty():return
    if leaving or film.active or ending_chain:return
    elapsed+=delta
    attack_timer=maxf(0,attack_timer-delta)
    interaction_timer=maxf(0,interaction_timer-delta)
    if mobile_controls!=null:
        if mobile_controls.consume_interact():interact()
        if mobile_controls.consume_attack() or (mobile_controls.held("attack") and attack_timer<=0.0):attack()
    if leaving or film.active or ending_chain:return
    # Le gorille et la panthère sont des GLB sans ossature. Respiration
    # légère du volume, sans leur attribuer les clips d’un autre animal.
    for i in [1,2]:
        if IDS[i] in freed:actors[i].model.scale.y=1.+.014*sin(elapsed*2.7+i)
    var delta_back:=player.position-return_portal.position
    if absf(delta_back.x)<2.68 and absf(delta_back.z)<.65 and delta_back.y<4.1:
        _back()
        return
    var delta_exit:=player.position-portal.position
    if boss_defeated and absf(delta_exit.x)<2.68 and absf(delta_exit.z)<.65 and delta_exit.y<4.1:
        _ending()
        return
    _refresh_quest()
    _update_compasses()
    notice_time=maxf(0,notice_time-delta)
    if notice_time==0.:
        message_label.text=L10n.display("Évite les cercles rouges ou saute à l’impact." if boss.unlocked and not boss_defeated else ("Revois la fin au portail d’aurore." if boss_defeated else "Approche chaque créature après le combat."))
    save_timer+=delta
    if save_timer>12.:
        save_timer=0
        _save_quest()

func _save_quest(exact:bool=false):
    if not replay.is_empty():return OK
    var cfg:=ConfigFile.new()
    cfg.set_value("quest","data",quest.save_data())
    cfg.set_value("rescue","freed",freed)
    cfg.set_value("rescue","defeated",defeated)
    cfg.set_value("boss","defeated",boss_defeated)
    cfg.set_value("boss","stage",stage)
    cfg.set_value("chapter","completed",chapter_complete)
    cfg.set_value("chapter","intro_seen",intro_seen)
    cfg.set_value("chapter","ending_outro_seen",ending_outro_seen)
    cfg.set_value("chapter","ending_finale_seen",ending_finale_seen)
    cfg.set_value("campaign","active",campaign_active)
    if is_instance_valid(player):cfg.set_value("john","position",player.position)
    if exact:Checkpoint.capture(cfg,player,10,{"life":life,"boss_hp":boss.hp,"shield":shield})
    var error:=Checkpoint.atomic_save(cfg,SAVE) if exact else cfg.save(SAVE)
    if error!=OK:
        push_warning("Échec de la sauvegarde du sanctuaire : "+error_string(error))
        _say("Sauvegarde impossible. Vérifie l’espace disponible.")
    else:_sync_progress()
    return error

func _load_quest():
    var cfg:=ConfigFile.new()
    if cfg.load(SAVE)!=OK:return
    quest.load_data(cfg.get_value("quest","data",{}))
    for i in range(5):
        if IDS[i] in cfg.get_value("rescue","freed",[]):freed.append(IDS[i])
        if IDS[i] in freed or IDS[i] in cfg.get_value("rescue","defeated",[]):defeated.append(IDS[i])
    stage=clampi(int(cfg.get_value("boss","stage",0)),0,2) if freed.size()==5 else 0
    boss_defeated=stage==2 and bool(cfg.get_value("boss","defeated",false))
    chapter_complete=boss_defeated and bool(cfg.get_value("chapter","completed",false))
    intro_seen=bool(cfg.get_value("chapter","intro_seen",false))
    ending_outro_seen=boss_defeated and bool(cfg.get_value("chapter","ending_outro_seen",false))
    ending_finale_seen=ending_outro_seen and bool(cfg.get_value("chapter","ending_finale_seen",false))
    saved_position=cfg.get_value("john","position",Vector3.INF)

func _sync_progress():
    if not replay.is_empty():return
    xp=Campaign.sync(10,freed,defeated,quest.state=="completed",boss_defeated,chapter_complete)

func _leave():
    if film.active or leaving:return
    if _save_quest()==OK:
        leaving=true
        get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn")

func _make_boss():
    if is_instance_valid(boss):
        boss.hide()
        boss.queue_free()
    boss=Boss.new()
    boss.name="BossSanctuaire"+str(stage)
    boss.stage=stage
    add_child(boss)
    boss.set_unlocked(freed.size()==5)
    if boss_defeated:boss.pacify()
    boss.damage_player.connect(_damage_player)
    boss.conquered.connect(_boss_won)
    shield=quest.state=="completed" and not boss_defeated

func _make_portal():
    return_portal=PortalScript.new()
    world.add_child(return_portal)
    return_portal.position=Vector3(0,0,71)
    return_portal.set_meta("title","Retour • Usine du Père Noël")
    return_portal.set_open(true)
    _nameplate(return_portal,"Retour • chapitre 9",6.4)
    portal=PortalScript.new()
    world.add_child(portal)
    portal.position=Vector3(0,0,-66)
    portal.set_meta("title","Portail d’aurore")
    portal.set_open(boss_defeated)
    _nameplate(portal,"Portail d’aurore",6.4)

func _back():
    if leaving:return
    leaving=true
    player.position=ENTRY
    if _save_quest()!=OK:
        leaving=false
        return
    if not Campaign.travel(self,9):
        leaving=false
        _say("Retour indisponible. Réessaie au portail.")

func _damage_player():
    if hurt_cooldown>0 or chapter_complete:return
    hurt_cooldown=.85
    AudioDirector.effect(player,"hit")
    if shield and boss.unlocked and player.position.distance_to(Boss.HOME)<15:
        shield=false
        world.release(player.position)
        _say("La lumière de Sélian a absorbé le coup.")
        return
    life=maxi(0,life-1)
    if life==0:
        life=max_health()
        player.position=Vector3(0,.15,-32) if freed.size()==5 else ENTRY
        player.velocity=Vector3.ZERO
        shield=quest.state=="completed"
        boss.reset_fight()
        _say("Tu reprends au dernier combat. Tes sauvetages restent acquis.")
        _save_quest()

func _boss_won():
    world.release(boss.position)
    if stage<2:
        stage+=1
        life=max_health()
        _make_boss()
        _save_quest()
        var line:="Le dragon a rompu ses chaînes. Le Tisseur quitte enfin l’ombre." if stage==1 else "Le masque se brise. Derrière lui, un visage humain."
        _say(line)
        film.play("boss",boss,Callable(),line)
    else:
        boss_defeated=true
        shield=false
        portal.set_open(true)
        world.sunrise(1.)
        _save_quest()
        _ending()

func _ending():
    if not boss_defeated or film.active or ending_chain or leaving or not replay.is_empty():return
    ending_chain=true
    if not ending_outro_seen:
        film.play("outro",null,_outro_finished)
    elif not ending_finale_seen:
        _epilogue()
    else:
        _complete_chapter()

func _outro_finished():
    ending_outro_seen=true
    if _save_quest()!=OK:
        ending_chain=false
        ending_outro_seen=false
        return
    _epilogue.call_deferred()

func _epilogue():
    if leaving or not ending_chain or film.active:return
    film.play("finale",null,_finale_finished)

func _finale_finished():
    ending_finale_seen=true
    _complete_chapter.call_deferred()

func _complete_chapter():
    if not ending_outro_seen or not ending_finale_seen:
        ending_chain=false
        return
    chapter_complete=true
    player.position=Vector3(0,.15,-59)
    player.velocity=Vector3.ZERO
    if _save_quest()!=OK:
        chapter_complete=false
        ending_finale_seen=false
        ending_chain=false
        return
    _refresh_quest()
    _say(BonusWords.get_text(L10n.language,10))
    _go_bonus.call_deferred()

func _go_bonus()->void:
    ending_chain=false
    if leaving or not replay.is_empty() or not chapter_complete or not ending_outro_seen or not ending_finale_seen:return
    leaving=true
    if _save_quest()!=OK or not Campaign.travel(self,11):
        leaving=false
        _say(BonusWords.get_text(L10n.language,10))

func _main_objective()->Node3D:
    if chapter_complete:return portal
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

func hero_level()->int:
    return 1+int(xp/200)

func max_health()->int:
    return 5+mini(6,hero_level()-1)

func hero_damage()->int:
    return 1+mini(3,int((hero_level()-1)/3))


func _district()->String:
    if player.position.z<-34:return "L’astrolabe du Tisseur"
    if player.position.z>46:return "Le parvis des aurores"
    if player.position.z>20:return "La nef des glaces"
    if player.position.z>-8:return "Les bassins stellaires"
    return "Les piliers du dragon"

func _secondary_target()->Node3D:
    if quest.state=="completed":return null
    if quest.state=="available" or quest.collected.size()==3:return actors[-1]
    var best:Node3D
    var distance:=INF
    for shard in shards.values():
        if not shard.visible:continue
        var d:float=player.position.distance_to(shard.position)
        if d<distance:best=shard;distance=d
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
        secondary_compass.update_target(player.camera_basis().inverse()*diff,diff.length(),str(side.get_meta("title","Maître Sélian")),Color("#dba5ff"))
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




func can_save_and_quit()->bool:
    return replay.is_empty() and not leaving and not film.active and not ending_chain and is_instance_valid(player)

func save_and_quit()->bool:
    if not can_save_and_quit():return false
    campaign_active=true
    return _save_quest(true)==OK

func _restore_manual_checkpoint()->void:
    var data:=Checkpoint.restore(SAVE,10,player)
    if data.is_empty():return
    life=clampi(int(data.get("life",max_health())),1,max_health())
    if not boss_defeated and is_instance_valid(boss):boss.hp=clampi(int(data.get("boss_hp",boss.hp)),1,boss.max_hp)
    shield=bool(data.get("shield",shield))
