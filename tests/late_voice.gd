extends "res://tests/qa_audio.gd"
# Run in a fresh XDG_DATA_HOME. Reuse the original Vorbis decoder while
# keeping the initial 93-clip inventory independent from these 90 additions.
const Story=preload("res://scripts/story_intro.gd")
const Films=preload("res://scripts/films.gd")
const SCENES=["res://scenes/chapter8_preview.tscn","res://scenes/chapter9.tscn","res://scenes/chapter10.tscn"]
const BOSS_LINES=[
    "Le dernier sceau se brise. Le dragon de cristal déploie ses ailes.",
    "Le dragon a rompu ses chaînes. Le Tisseur quitte enfin l’ombre.",
    "Le masque se brise. Derrière lui, un visage humain."]
const EARLY=[
    "Les deux trains roulent de nouveau. Merci !",
    "L’Express et le train rouge reprennent du service !",
    "L’Express et le train rouge sont bloqués. Retrouve le levier dans l’atelier ouest et rapporte-le-moi.",
    "l’Olympe te remercie, héros.",
    "les quatre reliques sont réunies !",
    "retrouve les reliques de la guerre, de la création, de l’invisibilité et de la prospérité. Rapporte-les-moi.",
    "merci, la clé magique est à l’abri.",
    "tu as retrouvé la clé magique ! Mission accomplie.",
    "retrouve la clé magique perdue dans les dunes et rapporte-la-moi. C’est facultatif.",
    "Merci, les plans de la ville sont réunis.",
    "Merci, aventurier. Les trois âmes sont réunies.",
    "Merci, aventurier. La rivière et la forêt se souviennent de toi.",
    "les deux champignons sont réunis. Mission accomplie !",
    "retrouve mes deux champignons dans les bois. C'est facultatif.",
    "les trois âmes sont réunies ! Mission accomplie.",
    "retrouve les trois âmes perdues. C'est facultatif.",
    "les trois plans sont réunis ! Mission accomplie.",
    "retrouve exactement trois plans perdus dans les quartiers, puis rapporte-les-moi.",
    "retrouve les trois orbes bleues puis libère le crabe. C'est facultatif."]
var played:Dictionary={}
var seconds_total:=0.0

func _recording(player:AudioStreamPlayer,words:String) -> void:
    var path:=DIR+"late_"+words.md5_text()+".ogg"
    assert(player.playing and player.stream!=null and player.stream.resource_path==path,"Wrong audio for "+words)
    if played.has(words):return
    var voice:=player.stream as AudioStreamOggVorbis
    assert(voice!=null and not voice.has_loop())
    var issue:=_decode(voice)
    assert(issue.is_empty(),issue+" "+words)
    played[words]=true
    seconds_total+=voice.get_length()

func _hear(f) -> void:
    f.step(.22)
    assert(f.active and f.voiced and not f.native_voice and not f.muted)
    _recording(f.audio_player,f.subtitle.text)
    assert(f.hold>=f.audio_player.stream.get_length())

func _all_lines(f) -> void:
    f.set_process(false)
    for k in range(f.rows.size()):
        _hear(f)
        f.next_line()
    assert(not f.active and not f.audio_player.playing)

func _run() -> void:
    _manifest()
    assert(expected.size()==COUNT)
    var prologue:=Story.new()
    root.add_child(prologue)
    prologue.set_process(false)
    for k in Story.LINES.size():
        prologue.clock=Story.TIMES[k]+.18
        prologue.update_frame()
        _recording(prologue.audio_player,Story.LINES[k])
    prologue.finish()
    prologue.queue_free()
    await process_frame
    var director:=Films.new()
    root.add_child(director)
    director.setup(self,7)
    director.kind="quest"
    for phrase in EARLY:
        director.subtitle.text=phrase
        director._speak()
        _recording(director.audio_player,phrase)
        director._stop_audio()
    director.queue_free()
    await process_frame
    assert(played.size()==28)
    print("PROLOGUE 9 / EARLY SIDE QUESTS 19 / RECORDED SPEECH PASS")
    var cfg:=ConfigFile.new()
    cfg.set_value("chapter","index",7)
    cfg.set_value("chapter","finished",true)
    cfg.set_value("chapter","defeated",true)
    cfg.set_value("chapter","world_states",{"8":{"finished":true},"9":{"finished":true}})
    cfg.set_value("chapter","xp",5000)
    assert(cfg.save(SAVE)==OK)
    for ch in [8,9,10]:
        var game=load(SCENES[ch-8]).instantiate()
        root.add_child(game)
        current_scene=game
        var f=game.film
        assert(f.active and f.kind=="intro")
        _all_lines(f)
        f.play("outro")
        _all_lines(f)
        for k in range(6):
            if k in [2,3,4]:assert(game.quest.collect(game.quest.IDS[k-2]))
            var prompt:String=game.quest.talk()
            f.play("quest",game.actors.back(),Callable(),prompt)
            assert(f.subtitle.text==prompt)
            if k==0:
                _hear(f)
                f.mute_button.pressed.emit()
                assert(f.muted and not f.audio_player.playing and f.subtitle.text==prompt)
                f.mute_button.pressed.emit()
            _all_lines(f)
        assert(game.quest.state=="completed")
        for i in range(5):
            f.play("rescue",game.actors[i])
            f.set_process(false)
            f.next_line() # The opening replies are the original h1–h5.
            _hear(f)
            f.skip()
        f.play("outro")
        _all_lines(f)
        if ch==10:
            for phrase in BOSS_LINES:
                f.play("boss",game.boss,Callable(),phrase)
                _all_lines(f)
            f.play("finale")
            _all_lines(f)
        assert(game.player.is_physics_processing())
        game.queue_free()
        await process_frame
        await process_frame
        print("DUBBING PASS CH",ch," / 6 QUEST STATES / 5 RESCUES / BOTH OUTROS")
    assert(played.size()==90,"Missing recorded lines: "+str(90-played.size()))
    print("LATE VOICE PASS 90 OGG / MUTE / RESUME / %.2f seconds decoded"%seconds_total)
    await create_timer(.16).timeout
    quit()
