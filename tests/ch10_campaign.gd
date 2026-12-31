extends SceneTree
# Run only in a fresh XDG_DATA_HOME. This exercises the actual scene, attacks,
# quest interactions, stage saves and both end films, with no external service.
const Path="res://scenes/chapter10.tscn"
const Chapter=preload(Path)
const Campaign=preload("res://scripts/late_campaign.gd")
const SAVE="user://chapter1.cfg"
var g

func _initialize():
    var home:=OS.get_environment("XDG_DATA_HOME")
    if home.is_empty() or not ProjectSettings.globalize_path(SAVE).begins_with(home+"/") or FileAccess.file_exists(SAVE) or FileAccess.file_exists("user://chapter10.cfg"):
        push_error("Use an isolated, empty XDG_DATA_HOME")
        quit(1)
        return
    OS.set_environment("CHK_SKIP_FILMS","0")
    call_deferred("_run")

func _meet(n):
    g.player.position=n.position+Vector3(.1,.06,1.14)
    g.player.velocity=Vector3.ZERO
    g.interaction_timer=0
    assert(g._nearest()==n)
    g.interact()

func _skip(kind:String):
    assert(g.film.active and g.film.kind==kind,"Expected "+kind)
    g.film.step(.25)
    g.film.skip()

func _strike(target):
    g.player.position=target.position+Vector3(0,.15,2.)
    g.attack_timer=0.
    g.attack()

func _load_scene():
    g=Chapter.instantiate()
    root.add_child(g)
    current_scene=g
    assert(g.actors.size()==6 and g.shards.size()==3)

func _run():
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","world_states",{"9":{"finished":true},"8":{"finished":true}})
    cfg.set_value("chapter","xp",5240)
    assert(cfg.save(SAVE)==OK)
    _load_scene()
    await process_frame
    _skip("intro")
    assert(g.intro_seen and not g.boss.unlocked)
    _meet(g.portal)
    assert(not g.portal.opened and not g.film.active)
    _meet(g.shards.source)
    assert(g.quest.collected.is_empty())
    _meet(g.actors[-1])
    assert(g.film.subtitle.text.contains("éclats"))
    _skip("quest")
    _meet(g.actors[-1])
    _skip("quest")
    for id in g.shards:
        _meet(g.shards[id])
        assert(not g.shards[id].visible)
        assert(not g.quest.collect(id))
        _meet(g.actors[-1])
        _skip("quest")
    _meet(g.actors[-1])
    _skip("quest")
    assert(g.quest.state=="completed" and g.shield)
    print("CH10 QUEST PASS • 3 shards, 6 dialogue states, intro and gate lock")
    for i in range(5):
        _meet(g.actors[i])
        assert(not g.film.active and g.freed.size()==i)
        var guard:Dictionary=g.guards[i]
        for j in range(5):
            if guard.hp>0:_strike(guard.body)
        _meet(g.actors[i])
        _skip("rescue")
        await process_frame
    _skip("boss")
    assert(g.boss.unlocked and g.xp==5740)
    print("CH10 RESCUES PASS • 5 guards, 5 rescues, XP and dragon awakening")
    for phase in range(3):
        var boss=g.boss
        assert(phase==g.stage and not g.boss_defeated and not g.portal.opened)
        g.player.position=boss.position+Vector3(0,.05,2.)
        var hp:int=g.life
        boss._prepare(g.player,2.0)
        assert(boss.telegraph.visible)
        boss.tick(1.34,g.player)
        assert(g.life==hp and not g.shield)
        g.hurt_cooldown=0
        g._damage_player()
        assert(g.life==hp-1)
        for j in range(16):
            if not boss.defeated:_strike(boss)
        if phase<2:
            _skip("boss")
            assert(g.stage==phase+1)
            g.queue_free()
            await process_frame
            await process_frame
            _load_scene()
            assert(not g.film.active and g.stage==phase+1 and g.freed.size()==5 and g.xp==5740)
    assert(g.boss_defeated and g.portal.opened and not g.chapter_complete)
    _skip("outro")
    assert(g.film.kind=="finale")
    for i in range(4):
        g.film.next_line()
        g.film.step(.18)
    _skip("finale")
    assert(g.chapter_complete and not g.film.active)
    assert(cfg.load(SAVE)==OK and cfg.get_value("chapter","xp",0)==5740)
    assert(cfg.get_value("chapter","world_states",{})["10"].finished)
    assert(Campaign.resume_path()==Path)
    g.queue_free()
    await process_frame
    await process_frame
    _load_scene()
    assert(g.chapter_complete and not g.film.active and not g.boss.collider.is_queued_for_deletion())
    _meet(g.portal)
    _skip("outro")
    _skip("finale")
    assert(not g.film.active and g.player.is_physics_processing() and g.xp==5740)
    print("CH10 ENDING PASS • 3 encounters, saves, finale, epilogue, replay and no XP duplication")
    g.queue_free()
    await process_frame
    await process_frame
    quit()
