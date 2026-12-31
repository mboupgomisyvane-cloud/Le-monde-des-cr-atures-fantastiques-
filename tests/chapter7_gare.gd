extends SceneTree
# End-to-end test of the chapter's actual interaction, combat and save systems.
# Run in a private XDG_DATA_HOME used only for the CI fixture.
const Models=preload("res://scripts/model_assets.gd")
const SAVE="user://chapter1.cfg"
const ANIMALS={
    "CH7-Bison-de-Cuivre-Anime.glb":"copper_stamp",
    "CH7-Blaireau-Magnetique-Anime.glb":"magnetic_sniff",
    "CH7-Loutre-des-Aiguillages-Anime.glb":"switch_play",
    "CH7-Lynx-des-Signaux-Anime.glb":"signal_scan",
    "CH7-Mante-Metallique-Anime.glb":"metal_guard",
}

func _initialize() -> void:
    call_deferred("_run")

func _near(g,n) -> void:
    g.player.position=n.position+Vector3(.65,.12,0)
    g.player.velocity=Vector3.ZERO

func _use(g,n) -> void:
    _near(g,n)
    g._find_target()
    assert(g.interact_target==n,"Interaction did not resolve to "+str(n.name))
    g.interact()

func _moving_keys(clip:Animation) -> bool:
    for track in range(clip.get_track_count()):
        if not clip.track_is_enabled(track) or clip.track_get_key_count(track)<2: continue
        var first=clip.track_get_key_value(track,0)
        for k in range(1,clip.track_get_key_count(track)):
            var value=clip.track_get_key_value(track,k)
            if value is Vector3 and first is Vector3 and first.distance_to(value)>.00001: return true
            if value is Quaternion and first is Quaternion and absf(first.dot(value))<.999999: return true
    return false

func _check_model(owner:Node3D,model:Node3D,file:String,clips:Array) -> void:
    assert(owner.get_meta("source_glb","")==file and ResourceLoader.exists(file))
    assert(is_instance_valid(model) and model.name=="ModeleGLB")
    assert(model.get_meta("source_glb","")==file)
    var bounds:=Models.mesh_bounds(model)
    assert(bounds.size.is_finite() and bounds.size.y>.15)
    var ap:=Models.animation_player(model)
    assert(ap!=null)
    for clip in clips:
        assert(ap.has_animation(clip),file+" missing "+str(clip))
        var anim:=ap.get_animation(clip)
        assert(anim.length>0.0 and anim.get_track_count()>0)
        if clip!="lever_engaged":
            assert(_moving_keys(anim),file+" empty motion "+str(clip))
    print("CH7 MODEL ",file.get_file()," | animations=",ap.get_animation_list().size())

func _snapshot(station) -> Dictionary:
    var positions:Dictionary={}
    assert(station.red_train!=station.special_train and station.red_train.get_meta("platform")==2)
    assert(station.special_train.position.x==26 and station.red_train.position.x==-26)
    for train in station.parked_trains:
        assert(train!=station.special_train and train!=station.red_train and not positions.has(train.get_instance_id()))
        assert(absf(train.position.x)==42.0,"Both inner tracks must be clear")
        for prior in positions.values():
            if prior.origin.x==train.position.x: assert(absf(prior.origin.z-train.position.z)>72.0)
        positions[train.get_instance_id()]=train.global_transform
    assert(positions.size()==4,"Only four trains must remain parked")
    return positions

func _parked(station,positions:Dictionary) -> void:
    assert(positions.size()==station.parked_trains.size())
    for train in station.parked_trains:
        assert(train.global_transform.is_equal_approx(positions[train.get_instance_id()]),"A parked train moved")

func _stationary(station,start:Transform3D,positions:Dictionary) -> void:
    assert(not station.train_running)
    assert(station.red_distance==0.0 and station.red_train.position==Vector3(-26,0,71))
    assert(station.red_signal_light.albedo_color.r>station.red_signal_light.albedo_color.g)
    for puff in station.red_steam: assert(not puff.visible)
    for i in range(60): station.tick(1.0/30.0)
    assert(station.red_distance==0.0 and station.red_train.position==Vector3(-26,0,71))
    assert(station.special_train.global_transform.is_equal_approx(start),"Special train moved before handover")
    _parked(station,positions)

func _running(station,positions:Dictionary) -> void:
    assert(station.train_running)
    var from:Vector3=station.special_train.global_position
    var red_from:Vector3=station.red_train.global_position
    assert(station.red_drive_wheels.size()==3 and station.red_steam.size()==10)
    var wheel:Transform3D=station.red_drive_wheels[0].transform
    var rod:Vector3=station.red_piston.position
    assert(station.red_signal_light.albedo_color.g>station.red_signal_light.albedo_color.r)
    for puff in station.red_steam: assert(puff.visible)
    for i in range(90): station.tick(1.0/30.0)
    assert(station.special_train.global_position.z<from.z-.5,"Express did not leave towards the north")
    assert(station.red_train.global_position.z>red_from.z+.5,"Red train did not leave towards the south")
    assert(not station.red_drive_wheels[0].transform.is_equal_approx(wheel))
    assert(not station.red_piston.position.is_equal_approx(rod))
    _parked(station,positions)

func _full_loop(station,positions:Dictionary) -> void:
    var north_wrap:=false
    var south_wrap:=false
    for i in range(500):
        var express:float=station.special_train.position.z
        var red:float=station.red_train.position.z
        station.tick(.1)
        assert(station.special_train.position.x==26 and station.red_train.position.x==-26)
        if station.special_train.position.z>express:
            assert(express < -173 and station.special_train.position.z>198)
            north_wrap=true
        if station.red_train.position.z<red:
            assert(red>227 and station.red_train.position.z < -144)
            south_wrap=true
    _parked(station,positions)
    assert(north_wrap and south_wrap)
    print("CH7 TWO MOVING TRAINS / SEPARATE TRACKS / TUNNEL LOOPS / FOUR PARKED PASS")

# The gameplay checks teleport to interactions. Independently test there is a
# walkable path on the flat concourse, with clearance for the player's capsule.
func _routes(g) -> void:
    var grid:=AStarGrid2D.new()
    grid.region=Rect2i(-43,-329,87,659)
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
    grid.update()
    var blockers:=0
    for shape in g.world_root.find_children("*","CollisionShape3D",true,false):
        if shape.disabled or not shape.shape is BoxShape3D: continue
        var size:Vector3=shape.shape.size
        var box:AABB=shape.global_transform*AABB(-size*.5,size)
        if box.end.y<=.01 or box.position.y>=1.8:continue
        blockers+=1
        # Half-metre cells. Expand by the 42 cm player radius plus tolerance.
        var lower:=Vector2i((Vector2(box.position.x,box.position.z)*2-Vector2.ONE*.90).ceil())
        var upper:=Vector2i((Vector2(box.end.x,box.end.z)*2+Vector2.ONE*.90).floor())
        grid.fill_solid_region(Rect2i(lower,upper-lower+Vector2i.ONE).intersection(grid.region))
    assert(blockers>0)
    var start:=Vector2i(roundi(g.player.position.x*2),roundi(g.player.position.z*2))
    assert(not grid.is_point_solid(start),"Station spawn is obstructed")
    var goals:Array=[g.npc,g.mushrooms[0],g.wolf,g.return_portal,g.portal]
    goals.append_array(g.creatures)
    goals.append_array(g.rescue_guards.values())
    for target in goals:
        var to:=Vector2i(roundi(target.position.x*2),roundi(target.position.z*2))
        var path:=grid.get_id_path(start,to)
        assert(not path.is_empty(),"Unreachable in station: "+str(target.name)+" at "+str(target.position))
    print("CH7 WALKABLE ROUTES PASS ",goals.size()," targets / ",blockers," obstacles")

func _reload() -> void:
    var old_id:int=current_scene.get_instance_id()
    root.get_node("Updater").resume_game=true
    assert(reload_current_scene()==OK)
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.get_instance_id()!=old_id:
            await process_frame
            assert(current_scene.chapter==7)
            return
    quit(1)
    assert(false,"Save reload failed")

func _run() -> void:
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","highest",7)
    cfg.set_value("chapter","xp",5000)
    cfg.set_value("chapter","position",Vector3(0,.25,140))
    assert(cfg.save(SAVE)==OK)
    root.get_node("Updater").resume_game=true
    var g=load("res://scenes/main.tscn").instantiate()
    root.add_child(g)
    current_scene=g
    await process_frame
    assert(g.chapter==7 and g.highest_chapter==7 and g.creatures.size()==5 and g.rescue_count()==0)
    assert(g.mushrooms.size()==1 and g.collected.is_empty() and not g.side_done)
    assert(not g.portal_open and not g.boss_defeated and not g.quest_started)
    assert(g.npc.name=="Conducteur de train" and g.mushrooms[0].name=="Levier perdu")
    assert(g._side_objective()==g.npc and g.mushrooms[0].get_meta("pickup_id")==1)
    var seen:Dictionary={}
    for animal in g.creatures:
        var file:String=animal.get_meta("source_glb","")
        assert(ANIMALS.has(file.get_file()) and not seen.has(file.get_file()))
        seen[file.get_file()]=true
        _check_model(animal,animal.get_meta("model"),file,["station_idle","alert_rail","rescue_joy","gentle_bow",ANIMALS[file.get_file()]])
    assert(seen.size()==5)
    _check_model(g.npc,g.npc.get_node("ModeleGLB"),g.CH7_CONDUCTOR,["quest_greeting","quest_explain","quest_wait","lever_pull","departure_signal"])
    _check_model(g.wolf,g.wolf.get_meta("model"),g.CH7_BOSS,["boss_intro","brake_charge","rail_slam","phase_rage","boss_defeat"])
    _check_model(g.mushrooms[0],g.mushrooms[0].get_node("ModeleGLB"),g.CH7_LEVER,["lever_idle","lever_collect","lever_pull","lever_engaged"])
    var bosses:=0
    for target in get_nodes_in_group("combat_targets"):
        if target.get_meta("kind","")=="boss": bosses+=1
    assert(bosses==1 and g.rescue_guards.size()==5)
    _routes(g)
    var station=g.builder.station
    var still:=_snapshot(station)
    var initial:Transform3D=station.special_train.global_transform
    assert(station.clock_hands.size()>=2)
    var hand:Transform3D=station.clock_hands[0].global_transform
    _stationary(station,initial,still)
    assert(not hand.is_equal_approx(station.clock_hands[0].global_transform),"Clock is frozen")
    # Neither finding the prop too early nor merely talking starts the train.
    _use(g,g.mushrooms[0])
    assert(g.collected.is_empty() and not g.side_done)
    _use(g,g.npc)
    assert(g.quest_started and g._side_objective()==g.mushrooms[0])
    _use(g,g.npc)
    _stationary(station,initial,still)
    _use(g,g.mushrooms[0])
    assert(g.collected==[1] and g._side_objective()==g.npc and not g.side_done)
    assert(not g.mushrooms[0].is_in_group("interactables"))
    assert(Models.animation_player(g.mushrooms[0]).current_animation=="lever_collect")
    g._find_target()
    assert(g.interact_target!=g.mushrooms[0])
    _stationary(station,initial,still)
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","collected")==[1])
    await _reload()
    g=current_scene
    station=g.builder.station
    still=_snapshot(station)
    _stationary(station,initial,still)
    assert(g.quest_started and not g.side_done and g.collected==[1] and g.xp==5000)
    assert(not g.mushrooms[0].visible and g._side_objective()==g.npc)
    _use(g,g.npc)
    assert(g.side_done and g.xp==5140 and g._side_objective()==null)
    assert(g.mushrooms.size()==1 and g.mushrooms[0].visible)
    assert(g.mushrooms[0].position.distance_to(g.npc.position)<5.0)
    assert(Models.animation_player(g.npc).current_animation=="lever_pull")
    assert(Models.animation_player(g.mushrooms[0]).current_animation=="lever_pull")
    assert(not station.train_running)
    g._station_departure_tick(.8)
    assert(not station.train_running,"Wait until the conductor finishes the lever movement")
    g._station_departure_tick(1.0)
    assert(Models.animation_player(g.npc).current_animation=="departure_signal")
    assert(Models.animation_player(g.mushrooms[0]).current_animation=="lever_engaged")
    _running(station,still)
    var play_camera:Camera3D=g.return_camera
    g._station_departure_tick(3.3)
    assert(root.get_camera_3d()==play_camera and not is_instance_valid(g.departure_camera))
    var red_moved:Vector3=station.red_train.global_position
    var moved:Vector3=station.special_train.global_position
    _use(g,g.npc)
    assert(g.xp==5140 and g.side_done and g.collected==[1])
    assert(station.special_train.global_position.is_equal_approx(moved),"Repeated dialogue restarted the train")
    assert(station.red_train.global_position.is_equal_approx(red_moved),"Repeated dialogue restarted the red train")
    _full_loop(station,still)
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","side_done"))
    await _reload()
    g=current_scene
    station=g.builder.station
    _running(station,_snapshot(station))
    assert(g.xp==5140 and g.side_done and g.mushrooms.size()==1 and g.collected==[1])
    _use(g,g.npc)
    assert(g.xp==5140 and g._side_objective()==null)
    print("CH7 LEVER FOUND / STATIONARY UNTIL DELIVERED / SYNCHRONIZED DEPARTURES / RELOAD PASS")
    _near(g,g.wolf)
    var hp:int=g.boss_hp
    g.attack()
    assert(g.boss_hp==hp and not g.portal_open)
    for animal in g.creatures:
        var id:String=animal.get_meta("id")
        _use(g,animal)
        assert(id not in g.rescued and g._guard_alive(id))
        var guard:Node3D=g.rescue_guards[id]
        assert(guard.get_meta("human_guard",false))
        for i in range(30):
            if not g._guard_alive(id):break
            g.attack_cooldown=0.0
            _near(g,guard)
            g.attack()
        assert(not g._guard_alive(id))
        _use(g,animal)
        assert(id in g.rescued and not animal.get_node("Sceau").visible)
    assert(g.rescue_count()==5 and g.xp==5640 and g.wildlife.size()==5)
    assert(g._objective()==g.wolf and not g.portal_open)
    _near(g,g.wolf)
    var ap:=Models.animation_player(g.wolf)
    g._station_boss_tick(.01)
    assert(ap.current_animation=="boss_intro")
    ap.stop()
    g.wolf_cooldown=0.0
    g._station_boss_tick(.01)
    assert(g.boss_windup and ap.current_animation=="brake_charge")
    g.wolf_cooldown=0.0
    g._station_boss_tick(.01)
    assert(not g.boss_windup and ap.current_animation=="rail_slam")
    for j in range(30):
        if g.boss_defeated:break
        g.attack_cooldown=0.0
        _near(g,g.wolf)
        g.attack()
    assert(g.boss_defeated and g.portal_open)
    # Simulate an existing save from 1.6.7 where station completion was recorded.
    g.chapter_complete=true
    g._save_progress()
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","finished"))
    await _reload()
    g=current_scene
    assert(g.chapter_complete and g.boss_defeated and g.portal_open and g.rescue_count()==5)
    assert(g.xp==5640 and g.side_done and g.collected==[1] and g.wildlife.size()==5)
    assert(not is_instance_valid(g.wolf) and g._objective()==g.portal)
    _running(g.builder.station,_snapshot(g.builder.station))
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://chapter8_preview.cfg"))
    g.player.position=g.portal.position+Vector3(0,0,2)
    g._check_portal()
    g.player.position=g.portal.position+Vector3(0,0,-.35)
    g._check_portal()
    assert(g.chapter8_loading)
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn":break
    assert(current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn")
    await process_frame
    var c=current_scene
    assert(c.campaign_active and c.player.get_meta("hero_name")=="John" and c.xp==5640)
    var camp:=ConfigFile.new()
    assert(camp.load(SAVE)==OK and camp.get_value("chapter","finished") and camp.get_value("chapter","xp")==5640)
    # Return through the other physical gate; station progress and current zone persist.
    c.player.position=c.return_portal.position+Vector3(0,0,-2)
    c._check_portals()
    c.player.position=c.return_portal.position+Vector3(0,0,.35)
    c._check_portals()
    assert(c.leaving)
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path=="res://scenes/main.tscn":break
    assert(current_scene!=null and current_scene.scene_file_path=="res://scenes/main.tscn")
    await process_frame
    assert(current_scene.chapter==7 and current_scene.chapter_complete)
    # Now simulate the first crossing after victory, with no completed flag yet.
    g=current_scene
    g.chapter_complete=false
    g._update_gate()
    g._save_progress()
    g.player.position=g.portal.position+Vector3(0,0,2)
    g._check_portal()
    g.player.position=g.portal.position+Vector3(0,0,-.35)
    g._check_portal()
    assert(g.chapter8_loading)
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn":break
    assert(current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn")
    await process_frame
    assert(current_scene.campaign_active and current_scene.xp==5640)
    print("CH7 FIRST CROSSING / COMPLETED SAVE / PHYSICAL PORTALS BOTH DIRECTIONS / PROGRESSION PRESERVED PASS")
    print("CH7 GAMEPLAY PASS 5 RESCUES / 1 LEVER / 2 TRAINS / BOSS / SAVE")
    quit()
