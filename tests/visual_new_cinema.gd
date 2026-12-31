extends SceneTree
# Headless QA or Xvfb stills. Use an isolated, empty user directory.
const Story=preload("res://scripts/story_intro.gd")
const Scenes=["res://scenes/chapter8_preview.tscn","res://scenes/chapter9.tscn","res://scenes/chapter10.tscn"]
var out:String
var captured:=0
var restored:=0

func _initialize():
    var home:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
    var saved:=ProjectSettings.globalize_path("user://chapter1.cfg")
    if home.is_empty() or not saved.begins_with(home+"/") or FileAccess.file_exists(saved):
        push_error("Use an isolated, empty XDG_DATA_HOME")
        quit(1)
        return
    OS.set_environment("CHK_SKIP_FILMS","0")
    out=OS.get_environment("FILM_QA_DIR")
    if not out.is_empty() and DisplayServer.get_name()!="headless":
        assert(DirAccess.make_dir_recursive_absolute(out)==OK)
    else:out=""
    call_deferred("_run")

func _still(tag:String):
    var camera:=root.get_camera_3d()
    assert(is_instance_valid(camera) and camera.global_transform.is_finite())
    if not out.is_empty():
        await RenderingServer.frame_post_draw
        var frame:=root.get_texture().get_image()
        assert(frame!=null and frame.get_width()>320)
        assert(frame.save_png(out.path_join(tag+".png"))==OK)
        captured+=1

func _restored():
    restored+=1

func _run():
    var scene:=Story.new()
    root.add_child(scene)
    scene.set_process(false)
    var shots:Dictionary={}
    for t in [1.4,5.9,9.3,14.4,17.4,20.1,24.7,28.6,31.0,33.5,36.4,39.6,42.4,45.0,47.7,50.4,53.0,55.8,58.4,63.4,68.1]:
        scene.clock=t
        scene.update_frame()
        assert(not scene.sub.text.is_empty() and scene.cam.current)
        shots[scene.shot]=1
        await process_frame
        if t in [9.3,14.4,20.1,50.4,68.1]:await _still("prologue-"+str(int(t)))
    assert(shots.size()==16)
    scene.finish()
    scene.queue_free()
    await process_frame
    await process_frame
    print("PROLOGUE PASS 16 CUTS / 10 VISIONS")
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","world_states",{"8":{"finished":true},"9":{"finished":true}})
    cfg.set_value("chapter","xp",5000)
    assert(cfg.save("user://chapter1.cfg")==OK)
    for ch in [8,9,10]:
        var game=load(Scenes[ch-8]).instantiate()
        root.add_child(game)
        current_scene=game
        await process_frame
        var f=game.film
        assert(f.active and f.kind=="intro")
        f.set_process(false)
        for k in 3:
            assert(f.idx==k and not f.subtitle.text.strip_edges().is_empty())
            f.step(.55)
            var previous:Transform3D=f.camera.global_transform
            f.step(.25)
            assert(not f.camera.global_transform.is_equal_approx(previous))
            await process_frame
            if (ch==8 and k==0) or (ch==9 and k==0) or (ch==10 and k==2):await _still("intro-"+str(ch))
            f.next_line()
        assert(not f.active and game.intro_seen)
        var guide=game.actors.back()
        game.player.position=guide.position+Vector3(.1,.1,1.5)
        for _i in 3:
            var phrase:String=game.quest.talk()
            f.play("quest",guide,Callable(),phrase)
            f.set_process(false)
            f.step(.78)
            assert(f.subtitle.text==phrase and not game.player.is_physics_processing())
            assert(f.voiced)
            await process_frame
            if _i==0 and ch==9:await _still("guide-9")
            f.skip()
            assert(not f.active and not f.audio_player.playing and game.player.is_physics_processing())
        game.portal.set_open(true)
        var save_pos:Vector3=game.player.position
        f.play("outro",null,_restored)
        f.set_process(false)
        for k in 3:
            f.step(.65)
            await process_frame
            if k==2 and ch==8:await _still("portal-8-9")
            f.next_line()
        f.skip()
        assert(not f.active and restored==ch-7 and game.player.position.is_equal_approx(save_pos))
        if ch==10:
            f.play("finale",null,_restored)
            f.set_process(false)
            for k in 5:
                f.step(.9)
                await process_frame
                if k in [1,4]:await _still("epilogue-"+str(k))
                f.next_line()
            assert(restored==4 and not f.active and game.player.is_ancestor_of(root.get_camera_3d()))
        print("MOVIE PASS ",ch," / INTRO / REPEAT QUEST / PORTAL / CAMERA")
        game.queue_free()
        await process_frame
        await process_frame
    if not out.is_empty():
        # Reproduce the user's CH6 ending with its actual camera and marble shader.
        var dome=load("res://scenes/main.tscn").instantiate()
        dome.chapter=6
        dome.highest_chapter=6
        dome.xp=4740
        dome.side_done=true
        dome.chapter_complete=true
        dome.boss_defeated=true
        root.get_node("Updater").resume_game=false
        root.add_child(dome)
        current_scene=dome
        await process_frame
        var scene6=dome.film
        if scene6.active:scene6.skip()
        scene6.play("outro")
        scene6.set_process(false)
        scene6.next_line()
        scene6.step(.95)
        await process_frame
        await _still("theon-6")
        scene6.skip()
        dome.queue_free()
        await process_frame
    print("NEW CINEMA PASS / ",captured," STILLS")
    quit()
