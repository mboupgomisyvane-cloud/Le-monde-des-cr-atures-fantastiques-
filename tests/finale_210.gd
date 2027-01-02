extends SceneTree
const Campaign=preload("res://scripts/late_campaign.gd")
const Archive=preload("res://scripts/cinema_archive.gd")
const Models=preload("res://scripts/model_assets.gd")
const IDs=["crocodile_cristal","gorille_cristal","panthere_cristal","elephant_cristal","pieuvre_cristal"]
func _initialize()->void:call_deferred("_test")
func _test()->void:
    assert(OS.get_environment("CHK_SKIP_FILMS")=="0")
    var main:=ConfigFile.new()
    main.set_value("chapter","index",7)
    main.set_value("chapter","finished",true)
    main.set_value("chapter","defeated",true)
    main.set_value("chapter","schema",3)
    main.set_value("chapter","world_states",{"7":{"finished":true,"defeated":true},"8":{"finished":true,"defeated":true},"9":{"finished":true,"defeated":true}})
    main.set_value("chapter","xp",5000)
    assert(main.save("user://chapter1.cfg")==OK)
    var final:=ConfigFile.new()
    final.set_value("rescue","freed",IDs)
    final.set_value("rescue","defeated",IDs)
    final.set_value("boss","stage",2)
    final.set_value("boss","defeated",true)
    final.set_value("chapter","completed",false)
    final.set_value("chapter","intro_seen",true)
    final.set_value("campaign","active",true)
    assert(final.save("user://chapter10.cfg")==OK)
    assert(not Campaign.bonus_unlocked())
    assert(change_scene_to_file("res://scenes/chapter10.tscn")==OK)
    await scene_changed
    await process_frame
    await process_frame
    var c=current_scene
    assert(c.film.active and c.film.kind=="outro" and c.film.rows.size()==3)
    assert(not c.chapter_complete and not Campaign.bonus_unlocked())
    # Advance via the normal end-of-last-line callback, rather than jumping scenes.
    while c.film.active and c.film.kind=="outro":c.film.next_line()
    await process_frame
    await process_frame
    assert(current_scene==c and c.film.active and c.film.kind=="finale")
    assert(c.film.rows.size()==5 and not c.chapter_complete)
    assert(final.load("user://chapter10.cfg")==OK)
    assert(final.get_value("chapter","ending_outro_seen",false) and not final.get_value("chapter","ending_finale_seen",false))
    assert(not Campaign.bonus_unlocked())
    while c.film.active and c.film.kind=="finale":c.film.next_line()
    await scene_changed
    c=current_scene
    assert(c.scene_file_path=="res://scenes/chapter_bonus.tscn")
    assert(final.load("user://chapter10.cfg")==OK)
    assert(final.get_value("chapter","ending_outro_seen",false) and final.get_value("chapter","ending_finale_seen",false) and final.get_value("chapter","completed",false))
    var films:Array=Archive.read_catalogue()[9].films
    assert(films[1].event=="outro" and films[2].event=="finale")
    assert(c.world.farm_model!=null and c.world.farm_model.find_children("*","MeshInstance3D",true,false).size()>50)
    assert(c.world.farm_model.find_child("WindRotor",true,false)!=null)
    assert(c.world.windmill!=null and c.world.windmill.is_playing())
    assert(c.world.wildlife.size()==10 and c.film_active and c.film_voice.stream!=null)
    for lang in ["fr","en","es","ja","zh","ko","ar","pt","de"]:
        for kind in ["intro","outro"]:
            var clip=load("res://assets/bonus/voices/"+lang+"_"+kind+".ogg")
            assert(clip is AudioStreamOggVorbis and clip.get_length()>5.)
    print("FINALE 210 PASS: chapter 10 outro then epilogue, persisted checkpoints, bonus only after finale, archive, detailed animated farm and 18 natural recordings")
    quit()
