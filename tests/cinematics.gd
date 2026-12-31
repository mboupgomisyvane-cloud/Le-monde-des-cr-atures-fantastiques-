extends SceneTree

# The normal smoke tests opt out of films. This fixture explicitly enables
# the same path as an installed game. Use a private, fresh XDG_DATA_HOME.
const Lines = preload("res://scripts/film_lines.gd")
const SAVE := "user://chapter1.cfg"
const ENTRY := "res://scenes/main.tscn"

func _initialize() -> void:
    OS.set_environment("CHK_SKIP_FILMS","0")
    var home:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
    if home.is_empty() or not ProjectSettings.globalize_path(SAVE).begins_with(home+"/") or FileAccess.file_exists(SAVE):
        push_error("Use an empty, isolated XDG_DATA_HOME for cinematic tests")
        quit(1)
        return
    call_deferred("_run")

func _check_catalogue() -> void:
    var scene=load(ENTRY).instantiate()
    assert(scene.PLAYABLE_CHAPTERS==7)
    assert(ProjectSettings.get_setting("audio/general/text_to_speech",false))
    for k in ["intro","rescue","outro"]:
        var snd:=load("res://assets/cinema/"+k+".ogg") as AudioStream
        assert(snd!=null and snd.get_length()>1.5)
    assert(Lines.INTRO.size()==7 and Lines.OUTRO.size()==7)
    var phrases:Dictionary={}
    for chapter in range(1,8):
        scene.chapter=chapter
        var here:Array=scene._layout()
        assert(here.size()==5)
        for animal in here:
            assert(Lines.THANKS.has(animal.id),"No line for "+animal.id)
            var gratitude:String=Lines.THANKS[animal.id]
            assert(gratitude.to_lower().contains("merci") and not phrases.has(gratitude))
            phrases[gratitude]=animal.id
        assert(Lines.INTRO[chapter-1].size()==3)
        assert(Lines.OUTRO[chapter-1].size()==4)
        assert(Lines.OUTRO[chapter-1][1]!=Lines.OUTRO[chapter-1][2])
    # This catalogue inspection never adds the scene to the tree. _ready()
    # would normally parent the film node and free it with its scene.
    if not scene.film.get_parent():scene.film.free()
    scene.free()
    assert(phrases.size()==35)
    print("CINEMATICS CATALOGUE PASS 7 CHAPTERS / 35 UNIQUE REPLIES")

func _new_station():
    var g=load(ENTRY).instantiate()
    g.chapter=7
    g.highest_chapter=7
    g.xp=5000
    root.get_node("Updater").resume_game=false
    root.add_child(g)
    current_scene=g
    return g

func _reload_station() -> void:
    var previous:int=current_scene.get_instance_id()
    root.get_node("Updater").resume_game=true
    assert(reload_current_scene()==OK)
    for i in range(180):
        await process_frame
        if current_scene!=null and current_scene.get_instance_id()!=previous:
            await process_frame
            assert(current_scene.chapter==7 and current_scene.intro_seen)
            assert(not current_scene.film.active,"Intro repeated after a reload")
            return
    quit(1)
    assert(false,"Failed to reload the station")

func _at(g,target:Node3D) -> void:
    g.player.position=target.position+Vector3(.60,.12,1.35)
    g.player.velocity=Vector3.ZERO

func _talk(g,target:Node3D) -> void:
    _at(g,target)
    g._find_target()
    assert(g.interact_target==target)
    g.interact()

func _handover(g) -> void:
    var station=g.builder.station
    assert(not station.train_running and not g.side_done)
    _talk(g,g.npc)
    assert(g.film.active and g.film.kind=="quest" and g.film.subtitle.text.contains("levier"))
    g.film.skip()
    assert(g.quest_started and not station.train_running)
    _talk(g,g.mushrooms[0])
    if g.film.active:g.film.skip()
    assert(g.collected==[1] and not station.train_running)
    _talk(g,g.npc)
    assert(g.side_done and g.collected==[1])
    assert(g.film.active and g.film.kind=="departure")

func _rescue(g,animal:Node3D) -> void:
    var id:String=animal.get_meta("id")
    var guard:Node3D=g.rescue_guards[id]
    var before:int=g.xp
    for hit in range(30):
        if not g._guard_alive(id):break
        _at(g,guard)
        g.attack_cooldown=0
        g.attack()
    assert(not g._guard_alive(id))
    _talk(g,animal)
    assert(g.film.active and g.film.kind=="rescue")
    assert(id in g.rescued and g.xp==before+g.XP_PER_RESCUE)
    assert(not animal.get_node("Sceau").visible)

func _portal(g) -> void:
    assert(g.rescue_count()==5 and not g.boss_defeated)
    for hit in range(30):
        if g.boss_defeated:break
        _at(g,g.wolf)
        g.attack_cooldown=0
        g.attack()
    assert(g.boss_defeated and g.portal_open)
    if g.film.active:g.film.skip()
    g.player.position=g.portal.position+Vector3(0,0,2)
    g._check_portal()
    g.player.position=g.portal.position+Vector3(0,0,-.35)
    g._check_portal()
    assert(g.film.active and g.film.kind=="outro")
    assert(not is_instance_valid(g.completion_panel),"Completion panel obscures the film")

func _play_seconds(film,seconds:float) -> void:
    for frame in range(ceili(seconds*30)):
        if not film.active:break
        film.step(1.0/30.0)

func _check_line(g,kind:String) -> String:
    var f=g.film
    assert(f.active and f.kind==kind,"Unexpected cinematic: "+str(f.kind))
    assert(is_instance_valid(f.camera) and root.get_camera_3d()==f.camera)
    assert(f.camera.global_transform.is_finite())
    assert(f.subtitle.is_visible_in_tree() and not f.subtitle.text.strip_edges().is_empty())
    assert(f.speaker.is_visible_in_tree() and not f.speaker.text.strip_edges().is_empty())
    return f.subtitle.text

func _check_control(g) -> void:
    assert(not g.film.active)
    assert(g.player.is_ancestor_of(root.get_camera_3d()),"Hero camera was not restored")
    assert(g.player.is_physics_processing() and g.player.is_processing_unhandled_input())

func _autoplay(g,kind:String,expected:Array) -> void:
    # Drive the normal game clock without advancing the script by hand.
    # Bound the simulated wait even if a speech backend fails to stop.
    var lines:Array=[]
    for frame in range(90*30):
        if not g.film.active:break
        if lines.is_empty() or g.film.subtitle.text!=lines.back():
            lines.append(_check_line(g,kind))
        assert(not g.player.is_physics_processing())
        assert(not g.player.is_processing_unhandled_input())
        g._process(1.0/30.0)
    assert(not g.film.active and lines==expected,"Incomplete autoplay: "+kind)
    assert(not g.film.audio_player.playing)

# This regression intentionally lives outside _handover() so that the original
# 92-clip inventory and its 19-cut audio playback test remain independent.
func _check_repeat_talk(g) -> void:
    var station=g.builder.station
    var travel:float=station.distance
    var travel_red:float=station.red_distance
    var xp_before:int=g.xp
    for i in range(3):
        _talk(g,g.npc)
        var words:=_check_line(g,"quest")
        assert(words=="Les deux trains roulent de nouveau. Merci !")
        assert(g.film.rows.size()==1)
        g.film.step(.25)
        var track:="res://assets/dialogues/late_"+words.md5_text()+".ogg"
        if ResourceLoader.exists(track):
            assert(g.film.audio_player.stream==load(track) and g.film.audio_player.playing)
        g.film.skip()
        _check_control(g)
        assert(g.xp==xp_before and g.side_done and g.departure_wait<=0)
        assert(station.train_running and station.distance==travel and station.red_distance==travel_red)
    print("CINEMATICS REPEAT TALK PASS / TRAIN AND REWARD UNCHANGED")

func _run() -> void:
    _check_catalogue()
    var g=_new_station()
    await process_frame
    assert(g.chapter==7 and not g.chapter_complete and g.creatures.size()==5)
    _play_seconds(g.film,.4)
    var intro:=_check_line(g,"intro")
    assert(intro==Lines.INTRO[6][0])
    var pose:Transform3D=g.film.camera.global_transform
    _play_seconds(g.film,.6)
    assert(not g.film.camera.global_transform.is_equal_approx(pose),"Static opening shot")
    _autoplay(g,"intro",Lines.INTRO[6])
    _check_control(g)
    assert(g.intro_seen and g.rescue_count()==0 and g.xp==5000)
    _handover(g)
    _play_seconds(g.film,.4)
    _check_line(g,"departure")
    g.film.skip()
    _check_control(g)
    assert(g.xp==5140 and g.side_done)
    # Skipping the camera must not leave the trains stuck.
    assert(g.builder.station.train_running)
    var engine:Vector3=g.builder.station.special_train.position
    var red:Vector3=g.builder.station.red_train.position
    for i in range(90):g.builder.station.tick(1.0/30.0)
    assert(engine.distance_to(g.builder.station.special_train.position)>.5)
    assert(red.distance_to(g.builder.station.red_train.position)>.5)
    _check_repeat_talk(g)
    _rescue(g,g.creatures[0])
    _play_seconds(g.film,.75)
    var thanks:=_check_line(g,"rescue")
    g.film.next_line()
    _play_seconds(g.film,.3)
    assert(_check_line(g,"rescue")!=thanks,"Rescue dialogue did not advance")
    assert(g.film.subtitle.text==Lines.THANKS[g.creatures[0].get_meta("species")])
    g.film.skip()
    _check_control(g)
    var cfg:=ConfigFile.new()
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","xp")==5240)
    await _reload_station()
    g=current_scene
    assert(g.xp==5240 and g.rescue_count()==1 and g.side_done and g.builder.station.train_running)
    for animal in g.creatures:
        if animal.get_meta("id") in g.rescued:continue
        _rescue(g,animal)
        var rank:int=g.rescue_count()
        _autoplay(g,"rescue",[Lines.HERO[rank-1],Lines.THANKS[animal.get_meta("species")]])
        _check_control(g)
    assert(g.xp==5640)
    _portal(g)
    _play_seconds(g.film,.65)
    assert(_check_line(g,"outro")==Lines.OUTRO[6][0])
    _autoplay(g,"outro",[Lines.OUTRO[6][0],Lines.OUTRO[6][1],Lines.OUTRO[6][3]])
    print("CINEMATICS AUTOPLAY PASS INTRO / RESCUE / OUTRO")
    # The outro is followed by the physical transition, not the old end screen.
    assert(g.chapter_complete and g.chapter8_loading and not is_instance_valid(g.completion_panel))
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","finished"))
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn":break
    assert(current_scene!=null and current_scene.scene_file_path=="res://scenes/chapter8_preview.tscn")
    await process_frame
    var c=current_scene
    assert(c.campaign_active and c.xp==5640)
    assert(c.film.active)
    c.film.skip()
    # The return portal preserves the station and keeps the intro from repeating.
    c.player.position=c.return_portal.position+Vector3(0,0,-2)
    c._check_portals()
    c.player.position=c.return_portal.position+Vector3(0,0,.35)
    c._check_portals()
    assert(c.leaving)
    for i in range(240):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path==ENTRY:break
    assert(current_scene!=null and current_scene.scene_file_path==ENTRY)
    await process_frame
    g=current_scene
    assert(g.intro_seen and not g.film.active)
    assert(g.chapter_complete and g.xp==5640 and g.rescue_count()==5)
    assert(g.side_done and g.builder.station.train_running and g.portal_open)
    print("CINEMATICS PASS INTRO / RESCUE / DEPARTURE / OUTRO / SAVE")
    quit()

