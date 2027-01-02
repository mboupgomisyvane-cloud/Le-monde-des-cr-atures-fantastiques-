extends SceneTree
const Words=preload("res://scripts/immersion_words.gd")
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
const Campaign=preload("res://scripts/late_campaign.gd")
func _initialize()->void:call_deferred("_test")
func _test()->void:
    var main:=ConfigFile.new()
    main.set_value("chapter","index",7)
    main.set_value("chapter","finished",true)
    main.set_value("chapter","defeated",true)
    main.set_value("chapter","xp",5000)
    assert(main.save("user://chapter1.cfg")==OK)
    var final:=ConfigFile.new()
    final.set_value("chapter","completed",true)
    final.set_value("boss","defeated",true)
    assert(final.save("user://chapter10.cfg")==OK)
    assert(change_scene_to_file("res://scenes/chapter_bonus.tscn")==OK)
    await scene_changed
    var c=current_scene
    c.set_process(false)
    c.player.set_physics_process(false)
    var pos:=Vector3(1.25,.25,47.5)
    c.player.position=pos
    c.player.yaw=.85
    c.player.pitch=-.37
    var audio:=root.get_node("AudioDirector")
    var f=audio.foley
    var count:=0
    for kind in f.COUNTS:
        var prev:=-1
        for i in range(12):
            var variant:int=f.choose_variant(kind,123)
            assert(variant>=0 and variant<int(f.COUNTS[kind]))
            if int(f.COUNTS[kind])>1:assert(variant!=prev)
            prev=variant
        for i in range(int(f.COUNTS[kind])):
            assert(f._get_stream("res://assets/sfx209/"+kind+str(i)+".ogg")!=null)
            count+=1
    assert(count==48)
    var cat:=Words.catalogue()
    assert(cat.size()==9)
    for lang in Words.LANGS:
        assert(not Words.label(lang,0).is_empty())
        for ch in range(1,11):
            assert(cat[lang][str(ch)].size()==6)
            # CI builds both original synthetic speaker variants for every sentence.
            if OS.get_environment("CHK_LOCAL_IMMERSION")!="1":
                for i in range(6):
                    for v in range(2):
                        assert(ResourceLoader.exists(Words.ROOT+lang+"/ch%02d_%d_%d.ogg"%[ch,i,v]))
    assert(f.surface_for(5,Vector3.ZERO,c)=="sand")
    assert(f.surface_for(9,Vector3.ZERO,c)=="wood")
    assert(f.surface_for(4,Vector3.ZERO,c)=="stone")
    assert(f.candidate_lines(0)==[0,1,6,7] and f.candidate_lines(1)==[2,3,6,7] and f.candidate_lines(2)==[4,5,6,7])
    var updater:=root.get_node("Updater")
    updater.show_settings(c)
    var button:=c.find_child("SaveAndQuit",true,false) as Button
    assert(is_instance_valid(button) and button.visible and not button.disabled)
    assert(paused)
    button.pressed.emit()
    await scene_changed
    assert(not paused and current_scene.scene_file_path=="res://scenes/menu.tscn")
    var saved:=ConfigFile.new()
    assert(saved.load("user://chapter_bonus.cfg")==OK)
    assert(saved.get_value(Checkpoint.SECTION,"position")==pos)
    assert(is_equal_approx(float(saved.get_value(Checkpoint.SECTION,"yaw")),.85))
    assert(is_equal_approx(float(saved.get_value(Checkpoint.SECTION,"pitch")),-.37))
    assert(Campaign.resume_path()=="res://scenes/chapter_bonus.tscn")
    assert(change_scene_to_file("res://scenes/chapter_bonus.tscn")==OK)
    await scene_changed
    c=current_scene
    c.set_process(false)
    c.player.set_physics_process(false)
    assert(c.player.position.distance_to(pos)<.02)
    assert(is_equal_approx(c.player.yaw,.85) and is_equal_approx(c.player.pitch,-.37))
    if OS.get_environment("CHK_LOCAL_IMMERSION")!="1":
        var villager:=Node3D.new()
        villager.name="TestResident"
        c.add_child(villager)
        villager.global_position=c.player.global_position+Vector3(1.,0,0.)
        villager.add_to_group("ambient_people")
        var nearby:Array[Node3D]=[villager]
        f._greet(c,c.player,4,nearby)
        assert(is_instance_valid(f.speech) and f.speech.bus==&"Voice")
        assert(is_instance_valid(f.caption) and not f.caption.text.is_empty())
    audio.begin_cinema(c,null)
    assert(not f.speaking() and f.sfx.is_empty())
    audio.end_cinema(c)
    audio.stop_all()
    c.queue_free()
    await process_frame
    print("IMMERSION 209 PASS: exact save button and resume / 48 distinct Foley clips / nine locales / contextual chatter / cinema priority")
    quit()
