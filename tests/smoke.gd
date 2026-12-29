extends SceneTree
func _initialize():
    call_deferred("_test")
func _set_current(s: Node) -> void:
    root.add_child(s)
    current_scene=s

func _near(scene: Node, node: Node3D) -> void:
    scene.player.position=node.position+Vector3(.65,.12,0)
    scene.player.velocity=Vector3.ZERO
    scene.interact()

func _attack_near(scene: Node,node: Node3D) -> void:
    scene.player.position=node.position+Vector3(.65,.12,0)
    scene.player.velocity=Vector3.ZERO
    scene.attack()

func _defeat_guard(scene: Node, animal: Node3D) -> void:
    var id:=String(animal.get_meta("id"))
    assert(scene._guard_alive(id),"each captive has its own guard")
    var guard: Node3D=scene.rescue_guards[id]
    assert(guard.get_meta("human_guard",false) and guard.has_node("ModeleGLB"))
    assert(not guard.is_in_group("interactables") and guard.is_in_group("combat_targets"))
    var ap=guard.get_meta("model").find_children("*","AnimationPlayer",true,false)[0]
    assert(ap.has_animation("walk") and ap.has_animation("attack_melee"))
    var before:int=scene.xp
    _near(scene,animal)
    assert(id not in scene.rescued and scene.xp==before,"cannot bypass guard")
    for hit in range(20):
        if not scene._guard_alive(id): break
        scene.attack_cooldown=0
        _attack_near(scene,guard)
    assert(not scene._guard_alive(id) and id in scene.defeated_guards)
    assert(scene.xp==before,"ordinary fights do not farm experience")
    _near(scene,animal)
    assert(id in scene.rescued)

func _test():
    var menu=load("res://scenes/menu.tscn").instantiate()
    _set_current(menu)
    await process_frame
    assert(menu.get_node_or_null("Jouer") is Button)
    assert(menu.get_node_or_null("Continuer") is Button)
    assert(menu.get_node_or_null("Réglages") is Button)
    menu._settings()
    assert(paused)
    paused=false
    menu.queue_free()
    await process_frame
    var updater=root.get_node("Updater")
    assert(updater.is_newer("1.2.2","1.2.1"))
    assert(not updater.is_newer("1.2.1","1.2.2"))
    var release={"tag_name":"v1.2.2","assets":[{"name":"game.apk","browser_download_url":updater.RELEASE_PREFIX+"v1.2.2/game.apk","size":12345678,"digest":"sha256:"+"a".repeat(64)}]}
    assert(updater.select_release(release,"1.1.2").digest.length()==64)
    print("UPDATE SELECTION / VERSION / TRUSTED URL / DIGEST PASS")
    updater.resume_game=false
    var scene=load("res://scenes/main.tscn").instantiate()
    _set_current(scene)
    await process_frame
    scene._build_touch_controls()
    var c=scene.mobile_controls
    assert(c.control_count()==6)
    assert(c.on_touch(10,c.joystick_center,true))
    assert(c.on_drag(10,c.joystick_center+Vector2(70,-70)))
    assert(c.movement_vector().length()<=1.001)
    assert(c.on_touch(11,c.button_centers["sprint"],true))
    assert(c.held("sprint"))
    c.on_touch(11,c.button_centers["sprint"],false)
    c.on_touch(10,c.joystick_center,false)
    for i in range(25): await physics_frame
    assert(scene.player.is_on_floor(),"forest ground collision")
    c.on_touch(20,c.joystick_center+Vector2(0,-85),true)
    for i in range(25): await physics_frame
    var speed: float=Vector2(scene.player.velocity.x,scene.player.velocity.z).length()
    assert(speed>3.1 and speed<=4.9)
    c.on_touch(21,c.button_centers["sprint"],true)
    for i in range(25): await physics_frame
    assert(Vector2(scene.player.velocity.x,scene.player.velocity.z).length()>speed+1.5)
    c.on_touch(21,c.button_centers["sprint"],false)
    c.on_touch(20,c.joystick_center,false)
    c.on_touch(22,c.button_centers["crouch"],true)
    for i in range(30): await physics_frame
    assert(scene.player.crouched)
    c.on_touch(22,c.button_centers["crouch"],false)
    for i in range(30): await physics_frame
    assert(not scene.player.crouched)
    c.on_touch(23,c.button_centers["jump"],true)
    for i in range(4): await physics_frame
    assert(scene.player.velocity.y>0)
    c.on_touch(23,c.button_centers["jump"],false)
    for i in range(80): await physics_frame
    assert(scene.player.is_on_floor())
    var initial_yaw:float=scene.player.yaw
    var initial_pitch:float=scene.player.pitch
    var touch_pos:=Vector2(650,350)
    assert(c.on_touch(40,c.joystick_center,true))
    assert(c.on_touch(41,touch_pos,true) and c.camera_finger==41)
    assert(c.on_drag(41,touch_pos+Vector2(130,-65)))
    for i in range(4): await physics_frame
    assert(absf(scene.player.yaw-initial_yaw)>.5 and absf(scene.player.pitch-initial_pitch)>.1)
    assert(c.joystick_finger==40)
    assert(c.on_touch(42,c.button_centers["attack"],true) and c.held("attack"))
    assert(c.camera_finger==41 and c.joystick_finger==40)
    c.on_touch(42,c.button_centers["attack"],false)
    c.on_touch(41,touch_pos,false)
    c.on_touch(40,c.joystick_center,false)
    c.clear_all()
    assert(c.camera_finger==-1 and c.joystick_finger==-1)
    print("SIX TOUCH CONTROLS / CAMERA ORBIT / MULTITOUCH / WALK / SPRINT / CROUCH / JUMP PASS")
    assert(scene.chapter==1 and scene.creatures.size()==5 and scene.enemies.size()==7)
    assert(get_nodes_in_group("city_cars").is_empty() and not is_instance_valid(scene.return_portal))
    assert(scene.rescue_guards.size()==5)
    var guard:Node3D=scene.rescue_guards["1:chat"]
    var guarded:Dictionary=scene.enemies[0]
    var guard_hp:int=guarded.hp
    _near(scene,guard)
    assert(guarded.hp==guard_hp,"interaction cannot attack")
    scene.attack_cooldown=0
    assert(c.on_touch(44,c.button_centers["attack"],true))
    c.on_touch(44,c.button_centers["attack"],false)
    for i in range(4): await process_frame
    assert(guarded.hp<guard_hp,"attack button hits human guard")
    assert(scene.player.attack_motion>0)
    print("HUMAN GUARD / ATTACK SEPARATE FROM INTERACTION / HERO ATTACK PASS")
    assert(scene._side_objective()==scene.npc)
    scene._update_ui()
    assert(scene.side_waypoint.visible and scene.waypoint.visible)
    assert(scene.side_waypoint.target_name.contains("Eldrin"))
    assert(scene.waypoint.tint!=scene.side_waypoint.tint)
    assert(scene.builder.spawn.z-scene.builder.exit.z>=450)
    assert(scene.builder.ambient.size()>=30)
    assert(scene.hero_level()==1 and scene.xp==0)
    var boss_level:int=scene.enemy_level()
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
        assert(scene.player.has_node("ModeleGLB"))
        assert(scene.npc.has_node("ModeleGLB"))
        assert(scene.wolf.has_node("ModeleGLB"))
        assert(scene.golden_cat.get_node("Animal").has_node("ModeleGLB"))
        for pickup in scene.mushrooms:
            assert(pickup.has_node("ModeleGLB"))
        print("ORIGINAL CHAPTER 1 GLB MODELS LOADED")
    _attack_near(scene,scene.wolf)
    assert(not scene.boss_awake and scene.boss_hp==scene.boss_max)
    scene.attack_cooldown=0
    _near(scene,scene.npc)
    assert(scene.quest_started)
    assert(scene._side_objective() in scene.mushrooms)
    for pickup in scene.mushrooms:
        assert(scene._side_objective() in scene.mushrooms)
        _near(scene,pickup)
    assert(scene.collected.size()==2 and scene._side_objective()==scene.npc)
    assert(scene.side_waypoint.target_name.contains("Retour"))
    _near(scene,scene.npc)
    assert(scene.side_done and not scene.side_waypoint.visible)
    for animal in scene.creatures:
        _defeat_guard(scene,animal)
    assert(scene.defeated_guards.size()==5 and scene.wildlife.size()==5)
    print("DUAL COMPASSES / NPC / ITEMS / RETURN / FIVE REQUIRED GUARDS PASS")
    # Simulate the freed animals at a different location than the stationary player.
    scene.player.position=scene.spawn_position
    scene.player.velocity=Vector3.ZERO
    var cat_brain=scene.wildlife[0]
    var cat_home:Vector3=cat_brain.home
    for i in range(420): await physics_frame
    assert(cat_brain.distance_walked>1.0 and cat_brain.state_changes>0,"independent animal roaming")
    assert(Vector2(cat_brain.body.position.x-cat_home.x,cat_brain.body.position.z-cat_home.z).length()<=cat_brain.radius+.2,"territory leash rather than following hero")
    assert(cat_brain.body.position.distance_to(scene.player.position)>20)
    print("WILDLIFE AUTONOMOUS ROAMING / TERRITORY / NO FOLLOW PASS")
    assert(scene.rescue_count()==5 and scene.rescued.size()==5)
    assert(scene.cat_captured and scene.hero_level()==3 and scene.xp==540)
    assert(scene.enemy_level()>boss_level and scene.max_health()==7)
    assert(not scene.portal_open)
    var check_xp:int=scene.xp
    _near(scene,scene.creatures[1])
    assert(scene.xp==check_xp,"no duplicate XP")
    print("CHAPTER 1 / FIVE RESCUES / XP / BALANCE / SECONDARY QUEST PASS")
    for i in range(14):
        if scene.boss_defeated: break
        scene.attack_cooldown=0
        _attack_near(scene,scene.wolf)
    assert(scene.boss_defeated and scene.portal_open)
    # Interacting with the gate must not teleport; approach then cross its actual center.
    scene.player.position=scene.portal.position+Vector3(0,0,2.0)
    scene.player.velocity=Vector3.ZERO
    scene.interact()
    assert(scene.chapter==1 and not scene.transitioning)
    scene._check_portal()
    scene.player.position=scene.portal.position+Vector3(0,0,-.35)
    scene._check_portal()
    assert(scene.transitioning)
    for i in range(30):
        await process_frame
        if current_scene!=null and current_scene!=scene: break
    await process_frame
    var second=current_scene
    assert(second!=null and second.chapter==2 and second.xp==540 and second.rescued.size()==5)
    assert(second.creatures.size()==5 and second.builder.spawn.z-second.builder.exit.z>=600)
    assert(second.return_portal.opened and get_nodes_in_group("city_cars").is_empty())
    # All deck samples must be walkable, including the endpoints.
    for z in [297,200,0,-200,-297]:
        second.player.position=Vector3(0,5.25,z)
        second.player.velocity=Vector3.ZERO
        for i in range(24): await physics_frame
        assert(second.player.is_on_floor(),"bridge continuous at "+str(z))
        assert(second.player.position.y>=4.96)
    print("PHYSICAL PORTAL CROSSING / CHAPTER 2 / CONTINUOUS BRIDGE PASS")
    assert(second._side_objective()==second.npc and second.rescue_guards.size()==5)
    for animal in second.creatures:
        if not animal.get_meta("aquatic",false): continue
        var visual:Node3D=animal.get_meta("model")
        var display:Node3D=animal.get_node("Animal")
        assert(absf(display.global_position.x)<=8.0 and display.global_position.y>=5.2,"captives presented above bridge")
        assert(animal.has_node("SocleAquatique"))
        if visual.name=="ModeleGLB":
            var bounds:AABB=visual.get_meta("display_bounds")
            assert(bounds.size.x<=3.81 and bounds.size.z<=10.51 and bounds.size.y>.2)
            assert(visual.has_node("Normalisation"))
    print("AQUATIC CAPTIVES ON VISIBLE TERRACES PASS")
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
        for animal in second.creatures:
            var pivot:Node3D=animal.get_node("Animal")
            assert(pivot.has_node("ModeleGLB"),"missing original creature "+String(animal.name))
            var model:Node3D=pivot.get_node("ModeleGLB")
            assert(not model.find_children("*","MeshInstance3D",true,false).is_empty())
            assert(not model.find_children("*","AnimationPlayer",true,false).is_empty())
        assert(second.crab.has_node("ModeleGLB"),"original crab missing")
        assert(second.wolf.has_node("ModeleGLB"),"original shark missing")
        for model in [second.crab.get_node("ModeleGLB"),second.wolf.get_node("ModeleGLB")]:
            assert(not model.find_children("*","MeshInstance3D",true,false).is_empty())
            assert(not model.find_children("*","AnimationPlayer",true,false).is_empty())
        print("ALL ORIGINAL CHAPTER 2 GLB MODELS AND ANIMATIONS LOADED")
    _near(second,second.npc)
    assert(second._side_objective() in second.mushrooms)
    for pickup in second.mushrooms:
        _near(second,pickup)
    assert(second._side_objective()==second.crab)
    _near(second,second.crab)
    assert(second.side_done and second.collected.size()==3 and not second.side_waypoint.visible)
    for animal in second.creatures:
        _defeat_guard(second,animal)
    assert(second.defeated_guards.size()==10 and second.wildlife.size()==6)
    second.player.position=second.spawn_position
    second.player.velocity=Vector3.ZERO
    for i in range(360): await physics_frame
    for brain in second.wildlife:
        assert(brain.distance_walked>.2,"animal moved: "+brain.species)
        if brain.aquatic:
            assert(absf(brain.body.position.x)>=13.49 and absf(brain.body.position.x)<=23.51)
            assert(brain.body.position.y>=.24 and brain.body.position.y<=.41)
            assert(not brain.body.get_node("SocleAquatique").visible)
        else:
            assert(absf(brain.body.position.y-5.0)<.1,"land creature stays on bridge")
    print("CHAPTER TWO / SIX INDEPENDENT TERRITORIES / AQUATIC LANES / BRIDGE SAFETY PASS")
    assert(second.rescue_count()==5 and second.rescued.size()==10 and second.xp==1140)
    assert(second.hero_level()==6 and second.enemy_level()>=6)
    var cfg:=ConfigFile.new()
    assert(cfg.load(second.SAVE_PATH)==OK)
    assert(cfg.get_value("chapter","index")==2 and cfg.get_value("chapter","xp")==1140)
    assert(cfg.get_value("chapter","rescued").size()==10)
    assert(cfg.get_value("chapter","defeated_guards").size()==10)
    for i in range(16):
        if second.boss_defeated: break
        second.attack_cooldown=0
        _attack_near(second,second.wolf)
    assert(second.boss_defeated and second.portal_open)
    second.player.position=second.portal.position+Vector3(0,0,2.0)
    second._check_portal()
    second.player.position=second.portal.position+Vector3(0,0,-.35)
    second._check_portal()
    assert(second.transitioning)
    for i in range(60):
        await process_frame
        if current_scene!=null and current_scene!=second: break
    await process_frame
    var third=current_scene
    assert(third!=null and third.chapter==3 and third.rescued.size()==10 and third.xp==1140)
    print("CHAPTER 2 / ORBS / CRAB / FIVE RESCUES / BOSS / CHAPTER 3 GATE / SAVE PASS")
    assert(third.creatures.size()==5 and third.mushrooms.size()==3 and third.rescue_guards.size()==5)
    assert(third.npc.name=="Fantôme mystérieux")
    assert(third.return_portal.opened and get_nodes_in_group("city_cars").is_empty())
    assert(third.builder.spawn.z-third.builder.exit.z>=550)
    for z in [274,220,110,30,-75,-160,-196,-237,-283]:
        third.player.position=Vector3(0,third.builder.height_at(0,z)+.3,z)
        third.player.velocity=Vector3.ZERO
        for i in range(20): await physics_frame
        assert(third.player.is_on_floor(),"chapter 3 walkable route at "+str(z))
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
        var models: Array[Node3D]=[]
        for animal in third.creatures: models.append(animal.get_meta("model"))
        models.append(third.npc.get_node("ModeleGLB"))
        models.append(third.wolf.get_node("ModeleGLB"))
        for alma in third.mushrooms: models.append(alma.get_node("ModeleGLB"))
        for model in models:
            assert(model.name=="ModeleGLB","chapter 3 original required")
            assert(not model.find_children("*","MeshInstance3D",true,false).is_empty())
            var ap:AnimationPlayer=preload("res://scripts/model_assets.gd").animation_player(model)
            assert(ap!=null and ap.get_animation_list().size()>0,"chapter 3 animation required")
        print("ALL ORIGINAL CHAPTER 3 GLB MODELS AND ANIMATIONS LOADED")
    _near(third,third.mushrooms[0])
    assert(third.collected.is_empty())
    _near(third,third.npc)
    for alma in third.mushrooms: _near(third,alma)
    assert(third.collected.size()==3 and third._side_objective()==third.npc)
    _near(third,third.npc)
    assert(third.side_done and third.xp==1240)
    for animal in third.creatures: _defeat_guard(third,animal)
    assert(third.rescue_count()==5 and third.rescued.size()==15 and third.xp==1740)
    for i in range(20):
        if third.boss_defeated: break
        third.attack_cooldown=0
        _attack_near(third,third.wolf)
    assert(third.boss_defeated and third.portal_open)
    third.player.position=third.portal.position+Vector3(0,0,2.0)
    third._check_portal()
    third.player.position=third.portal.position+Vector3(0,0,-.35)
    third._check_portal()
    assert(third.transitioning)
    assert(cfg.load(third.SAVE_PATH)==OK and cfg.get_value("chapter","index")==4)
    print("CHAPTER 3 / FOUR ZONES / FIVE RESCUES / THREE SOULS / BOSS / SAVE PASS")
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=third: break
    await process_frame
    var fourth=current_scene
    assert(fourth!=null and fourth.chapter==4 and fourth.xp==1740 and fourth.rescued.size()==15)
    assert(fourth.npc.name=="Architecte" and fourth.creatures.size()==5 and fourth.mushrooms.size()==3)
    assert(fourth.return_portal.opened and get_nodes_in_group("city_cars").size()==4 and get_nodes_in_group("player_city_vehicle").size()==1)
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
        assert(ResourceLoader.exists(fourth.RAT_BOSS),"original Rat warrior is mandatory")
    if ResourceLoader.exists(fourth.RAT_BOSS):
        assert(fourth.wolf.get_meta("source_glb","")==fourth.RAT_BOSS and not fourth.wolf.get_meta("provisional_model",false))
        var rat_ap: AnimationPlayer=preload("res://scripts/model_assets.gd").animation_player(fourth.wolf)
        assert(fourth.wolf.name=="Rat guerrier" and fourth.wolf.get_node("ModeleGLB")!=null)
        assert(rat_ap!=null and rat_ap.get_animation_list().size()>=76)
        for clip in ["idle","walk","guard","attack_melee","hit","defeat"]: assert(rat_ap.has_animation(clip))
        print("ORIGINAL RAT WARRIOR BOSS / ANIMATIONS PASS")
    var car: Node3D=get_nodes_in_group("city_cars")[0]
    var traffic=car.get_parent()
    var initial_car_pos:Vector3=car.position
    for i in range(24): await physics_frame
    assert(car.position.distance_to(initial_car_pos)>1.0,"car moves")
    fourth.player.position=car.position-car.basis.z*5.0
    fourth.player.velocity=Vector3.ZERO
    for i in range(50): await physics_frame
    assert(traffic.cars[0].speed<.1,"car yields for hero")
    print("FOUR ANIMATED CITY CARS / YIELD FOR HERO / NO TRAFFIC ELSEWHERE PASS")
    assert(fourth.get_tree().get_nodes_in_group("interactables").size()>=15)
    for z in [230,192,132,90,44,5,-45,-120,-165,-210,-244]:
        fourth.player.position=Vector3(0,.35,z)
        fourth.player.velocity=Vector3.ZERO
        for i in range(30): await physics_frame
        assert(fourth.player.is_on_floor(),"city road collision "+str(z))
    if OS.get_environment("REQUIRE_CHAPTER_ASSETS")=="1":
        for animal in fourth.creatures:
            var model: Node3D=animal.get_meta("model")
            assert(model.name=="ModeleGLB")
            var ap: AnimationPlayer=preload("res://scripts/model_assets.gd").animation_player(model)
            assert(ap!=null and ap.get_animation_list().size()>0)
        for plan in fourth.mushrooms:
            assert(plan.has_node("ModeleGLB") and plan.has_meta("plan_bone"))
            var sk: Skeleton3D=plan.find_children("*","Skeleton3D",true,false)[0]
            assert(sk.find_bone("Plan_"+str(plan.get_meta("plan_bone")))>=0)
        print("FIVE CHAPTER 4 ANIMATED GLBS / THREE ORIGINAL PLAN BONES PASS")
    _near(fourth,fourth.mushrooms[0])
    assert(fourth.collected.is_empty())
    _near(fourth,fourth.npc)
    for plan in fourth.mushrooms: _near(fourth,plan)
    assert(fourth.collected.size()==3 and fourth._side_objective()==fourth.npc)
    assert("architecte" in fourth._side_goal())
    _near(fourth,fourth.npc)
    assert(fourth.side_done and fourth.xp==1840)
    for animal in fourth.creatures: _defeat_guard(fourth,animal)
    assert(fourth.rescue_count()==5 and fourth.rescued.size()==20 and fourth.xp==2340)
    for brain in fourth.wildlife:
        assert(brain._clip(["idle","rest"])!="","chapter 4 idle animation")
        assert(brain._clip(["walk","marche","run"])!="","chapter 4 locomotion animation")
    if ResourceLoader.exists(fourth.RAT_BOSS):
        var rat_anim: AnimationPlayer=preload("res://scripts/model_assets.gd").animation_player(fourth.wolf)
        fourth.player.position=fourth.wolf.position+Vector3(0,0,5)
        fourth.boss_awake=true
        fourth.wolf_cooldown=2.0
        fourth._enemy_tick(.01)
        assert(rat_anim.current_animation=="walk")
        assert(fourth.wolf.basis.z.dot((fourth.player.position-fourth.wolf.position).normalized())>.95)
        fourth.player.position=fourth.wolf.position+Vector3(0,0,2.85)
        fourth.wolf_cooldown=0.0
        fourth._enemy_tick(.01)
        assert(fourth.boss_windup and rat_anim.current_animation=="guard")
        fourth.wolf_cooldown=0.0
        fourth._enemy_tick(.01)
        assert(not fourth.boss_windup and rat_anim.current_animation=="attack_melee")
        fourth._enemy_tick(.01)
        assert(rat_anim.current_animation=="attack_melee","attack must not be interrupted by idle")
        print("RAT WARRIOR / WALK / FACING / GUARD / MELEE PASS")
    for i in range(20):
        if fourth.boss_defeated: break
        fourth.attack_cooldown=0
        _attack_near(fourth,fourth.wolf)
    assert(fourth.boss_defeated and fourth.portal_open)
    # Chapter 4's portal is now the actual Chapter 5 entrance; prove transition and return.
    fourth.player_car.position=Vector3(6.5,.1,212)
    fourth.player_car.rotation.y=.4
    fourth.player.position=fourth.portal.position+Vector3(0,0,2.0)
    fourth._check_portal()
    fourth.player.position=fourth.portal.position+Vector3(0,0,-.35)
    fourth._check_portal()
    assert(fourth.transitioning)
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=fourth: break
    await process_frame
    var desert=current_scene
    assert(desert.chapter==5 and desert.highest_chapter==5 and desert.rescue_count()==0)
    assert(cfg.load(desert.SAVE_PATH)==OK and cfg.get_value("chapter","index")==5)
    print("CHAPTER 4 / CITY / FIVE RESCUES / THREE PLANS / BOSS / SAVE PASS")
    desert.player.position=desert.return_portal.position+Vector3(0,0,-2.0)
    desert._check_portal()
    desert.player.position=desert.return_portal.position+Vector3(0,0,.35)
    desert._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=desert: break
    await process_frame
    fourth=current_scene
    assert(fourth.chapter==4 and fourth.chapter_complete and fourth.portal_open)
    assert(fourth.player_car.position.distance_to(Vector3(6.5,.1,212))<.02)
    fourth.player.position=fourth.return_portal.position+Vector3(0,0,-2.0)
    fourth._check_portal()
    fourth.player.position=fourth.return_portal.position+Vector3(0,0,.35)
    fourth._check_portal()
    assert(fourth.transitioning)
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=fourth: break
    await process_frame
    var revisited=current_scene
    assert(revisited.chapter==3 and revisited.highest_chapter==5 and revisited.xp==2340)
    assert(revisited.rescue_count()==5 and revisited.boss_defeated and revisited.portal_open and revisited.side_done)
    assert(revisited.collected.size()==3 and not is_instance_valid(revisited.wolf) and revisited.wildlife.size()==5)
    assert(get_nodes_in_group("city_cars").is_empty() and get_nodes_in_group("player_city_vehicle").is_empty())
    _near(revisited,revisited.npc)
    assert(revisited.xp==2340,"no duplicate reward")
    revisited.player.position=revisited.portal.position+Vector3(0,0,2.0)
    revisited._check_portal()
    revisited.player.position=revisited.portal.position+Vector3(0,0,-.35)
    revisited._check_portal()
    for i in range(120):
        await process_frame
        if current_scene!=null and current_scene!=revisited: break
    await process_frame
    var city_again=current_scene
    assert(city_again.chapter==4 and city_again.chapter_complete and city_again.boss_defeated and city_again.portal_open)
    assert(city_again.rescued.size()==20 and city_again.xp==2340 and city_again.side_done and city_again.collected.size()==3)
    assert(not city_again.transitioning and get_nodes_in_group("city_cars").size()==4)
    assert(city_again.player_car.position.distance_to(Vector3(6.5,.1,212))<.02 and absf(city_again.player_car.rotation.y-.4)<.02)
    print("RETURN PORTAL / COMPLETION EXPLORATION / PER-WORLD SAVE / NO DUPLICATE XP PASS")
    print("ALL CHAPTER TESTS PASS")
    quit()
