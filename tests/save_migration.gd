extends SceneTree

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var cfg:=ConfigFile.new()
    var ids:Array[String]=[]
    for prefix in ["1:","2:","3:"]:
        for i in range(5): ids.append(prefix+str(i))
    cfg.set_value("chapter","schema",2)
    cfg.set_value("chapter","index",4)
    cfg.set_value("chapter","xp",1740)
    cfg.set_value("chapter","rescued",ids)
    cfg.set_value("chapter","quest",true)
    cfg.set_value("chapter","collected",[1,2])
    cfg.set_value("chapter","hp",6)
    assert(cfg.save("user://chapter1.cfg")==OK)
    var main=load("res://scripts/main.gd").new()
    main._load_state()
    assert(main.chapter==4 and main.highest_chapter==4 and main.xp==1740 and main.quest_started)
    assert(main.collected==[1,2] and main.player_hp==6 and not main.boss_defeated)
    main._remember_chapter()
    for index in range(1,4):
        main.chapter=index
        main._restore_chapter(index)
        assert(main.boss_defeated and main.chapter_complete and main.rescue_count()==5)
        assert(main.legacy_side_reward_unknown and main._award_side_reward(100).contains("ancienne sauvegarde"))
        assert(main.xp==1740)
    main.chapter=4
    main._restore_chapter(4)
    assert(main.collected==[1,2] and not main.boss_defeated and not main.legacy_side_reward_unknown)
    main._save_state(Vector3(0,.25,230))
    var restored=load("res://scripts/main.gd").new()
    restored._load_state()
    assert(restored.highest_chapter==4 and restored.chapter_states.size()==4 and restored.collected==[1,2])
    main.free()
    restored.free()
    print("SCHEMA 2 TO 3 / PREVIOUS BOSSES AND RESCUES / CURRENT QUEST / NO DUPLICATE XP PASS")
    quit()
