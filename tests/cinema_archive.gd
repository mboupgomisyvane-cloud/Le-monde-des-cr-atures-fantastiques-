extends SceneTree
const Archive=preload("res://scripts/cinema_archive.gd")
func _initialize()->void:
    call_deferred("_test")
func _test()->void:
    var cfg:=ConfigFile.new()
    var states:Dictionary={}
    var ids:Array=[]
    for ch in range(1,11):
        states[str(ch)]={"finished":ch<=9,"defeated":ch<=9,"side_done":ch==2}
        if ch<=9:
            for id in Archive.TITLES[ch-1].keys():ids.append(str(ch)+":"+id)
    cfg.set_value("chapter","schema",3)
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","world_states",states)
    cfg.set_value("chapter","rescued",ids)
    cfg.set_value("chapter","xp",9920)
    assert(cfg.save(Archive.MAIN)==OK)
    var before:=FileAccess.get_sha256(Archive.MAIN)
    var catalogue:=Archive.read_catalogue()
    assert(catalogue.size()==10)
    for ch in range(1,10):
        assert(catalogue[ch-1].completed)
        assert(catalogue[ch-1].films.size()==8 if ch==2 else catalogue[ch-1].films.size()==7)
    assert(not catalogue[9].completed and catalogue[9].films.is_empty())
    var fixture:=Node.new()
    root.add_child(fixture)
    assert(not Archive.start(fixture,10,"finale"))
    assert(not Archive.start(fixture,1,"rescue","not_an_animal"))
    assert(FileAccess.get_sha256(Archive.MAIN)==before)
    print("CINEMA ARCHIVE CATALOGUE PASS / 10 CHAPTERS / LOCKED / CRAB / READ ONLY")
    if OS.get_environment("CHK_CATALOGUE_ONLY")=="1":
        quit();return
    OS.set_environment("CHK_SKIP_FILMS","0")
    # Replay the real Chapter 2 crab and Chapter 8 entry through the real game
    # scenes; finishing or skipping must return to the menu, not advance.
    for entry in [[2,"bonus_rescue","crabe"],[8,"intro",""]]:
        assert(Archive.start(fixture,int(entry[0]),String(entry[1]),String(entry[2])))
        for i in range(120):
            await process_frame
            if is_instance_valid(current_scene) and "film" in current_scene and current_scene.film.active:break
        assert(is_instance_valid(current_scene) and current_scene.film.active)
        assert(current_scene.film.kind==entry[1])
        if entry[1]=="bonus_rescue":
            assert(current_scene.film.rows.size()==2)
            assert(ResourceLoader.exists("res://assets/dialogues/a_crabe.ogg"))
        current_scene.film.skip()
        for i in range(75):
            await process_frame
            if is_instance_valid(current_scene) and current_scene.scene_file_path=="res://scenes/menu.tscn":break
        assert(current_scene.scene_file_path=="res://scenes/menu.tscn")
        assert(FileAccess.get_sha256(Archive.MAIN)==before)
        assert(not root.has_meta(Archive.REQUEST))
    print("CINEMA ARCHIVE REPLAY PASS / ORIGINAL 3D / NO SAVE CHANGES")
    fixture.queue_free()
    quit()
