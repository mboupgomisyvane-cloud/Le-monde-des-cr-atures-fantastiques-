extends "res://tests/cinematics.gd"

# Local QA only. Use a fresh XDG_DATA_HOME and import the project first.
# Check the actual film player's recordings independently of the cue player
# and Android TTS. The accompanying NPC quest lines have their own q* keys.
const DIR := "res://assets/dialogues/"
const COUNT := 93
const PREFS := "user://cinema.cfg"

var expected:Dictionary={}
var clips:Dictionary={}
var failures:=PackedStringArray()
var cuts:=0

func _initialize() -> void:
    if FileAccess.file_exists(PREFS):
        push_error("Use an isolated, empty XDG_DATA_HOME for audio QA")
        quit(1)
        return
    super._initialize()

func _manifest() -> void:
    for ch in range(1,8):
        for i in range(3):expected["i%d_%d"%[ch,i]]=Lines.INTRO[ch-1][i]
        for i in range(4):expected["o%d_%d"%[ch,i]]=Lines.OUTRO[ch-1][i]
    for species in Lines.THANKS:expected["a_"+species]=Lines.THANKS[species]
    expected["a_crabe"]="Merci, John ! Je peux enfin rejoindre mes amis dans la rivière."
    for i in range(5):expected["h%d"%(i+1)]=Lines.HERO[i]
    for i in range(3):expected["d%d"%i]=Lines.DEPART[i]

func _decode(clip:AudioStreamOggVorbis) -> String:
    if clip==null:return "not an imported Vorbis stream"
    var seconds:=clip.get_length()
    if not is_finite(seconds) or seconds<.2:return "invalid duration "+str(seconds)
    if clip.has_loop():return "speech must not loop"
    var playback:=clip.instantiate_playback()
    if playback==null:return "cannot create playback"
    playback.start()
    var rate:=AudioServer.get_mix_rate()
    var frames:=0
    var audible:=0
    # Limit iteration if a damaged OGG never reports its end.
    var budget:=ceili((seconds+.1)*rate)
    while playback.is_playing() and frames<budget:
        var block:=playback.mix_audio(1.0,4096)
        if block.is_empty():break
        frames+=block.size()
        for sample in block:
            if not sample.is_finite():
                playback.stop()
                return "non-finite sample"
            if sample.length_squared()>.00001:audible+=1
    playback.stop()
    if absf(frames/rate-seconds)>.08:return "decoded duration disagrees with imported duration"
    if audible<rate*.025:return "silent or near-empty recording"
    return ""

func _inventory() -> bool:
    _manifest()
    if expected.size()!=COUNT:
        failures.append("catalogue size "+str(expected.size()))
        return false
    var missing:=PackedStringArray()
    var total:=0.0
    for key in expected:
        var path:String=DIR+key+".ogg"
        if not FileAccess.file_exists(path):
            missing.append(key)
            continue
        if not FileAccess.file_exists(path+".import") or not ResourceLoader.exists(path):
            failures.append(key+" not imported")
            continue
        var clip:=load(path) as AudioStreamOggVorbis
        var err:=_decode(clip)
        if not err.is_empty():
            failures.append(key+" "+err)
            continue
        clips[key]=clip
        total+=clip.get_length()
        print("QA_AUDIO CLIP ",key," %.3f s"%clip.get_length())
    if not missing.is_empty():
        failures.append("%d missing OGG: "%missing.size()+", ".join(missing))
    print("QA_AUDIO INVENTORY %d/%d | %.2f seconds decoded"%[clips.size(),COUNT,total])
    return clips.size()==COUNT and failures.is_empty()

func _expect(condition:bool,details:String) -> bool:
    if not condition:failures.append(details)
    return condition

func _playing(f,key:String) -> bool:
    var player:AudioStreamPlayer=f.audio_player
    if not _expect(f.active and f.current_key==key and f.subtitle.text==expected[key],key+" caption or cue mismatch"):return false
    f.step(.2)
    if not _expect(f.voiced and not f.native_voice and not f.muted,key+" did not use a recording"):return false
    if not _expect(player.playing and player.stream==clips[key] and not player.stream_paused,key+" wrong or paused stream"):return false
    return _expect(f.hold>=player.stream.get_length(),key+" caption timer cuts off the recording")

func _mute_test(g) -> bool:
    var f=g.film
    if not _playing(f,"i7_0"):return false
    # Give the Dummy audio driver time to mix a real part of this line.
    await create_timer(.14).timeout
    if not _expect(f.audio_player.playing and f.audio_player.get_playback_position()>0.0,"voice cursor did not advance"):return false
    f.mute_button.pressed.emit()
    var cfg:=ConfigFile.new()
    if not _expect(f.muted and not f.audio_player.playing and cfg.load(PREFS)==OK and cfg.get_value("dialogue","mute",false),"mute did not stop and save"):return false
    f.step(.35)
    if not _expect(not f.audio_player.playing and not f.native_voice and f.subtitle.is_visible_in_tree() and f.subtitle.text==expected.i7_0,"muting removed subtitles or resumed sound"):return false
    f.mute_button.pressed.emit()
    if not _expect(not f.muted and cfg.load(PREFS)==OK and not cfg.get_value("dialogue","mute",true),"unmute not saved"):return false
    if not _playing(f,"i7_0"):return false
    print("QA_AUDIO MUTE / RESUME PASS")
    return true

func _sequence(g,keys:Array) -> bool:
    var f=g.film
    for i in range(keys.size()):
        var key:String=keys[i]
        if not _playing(f,key):return false
        if i+1<keys.size():f.next_line()
        else:f.skip()
        if not _expect(not f.audio_player.playing and not f.native_voice and not f.voiced,key+" leaked across the cut"):return false
        cuts+=1
    return _expect(not f.active and not f.cue.playing,"film or sound effect still running after skip")

func _gameplay() -> bool:
    var g=_new_station()
    # Advance only the director manually. Keep its AudioStreamPlayer running.
    g.set_process(false)
    g.set_physics_process(false)
    await process_frame
    if not await _mute_test(g):return false
    if not _sequence(g,["i7_0","i7_1","i7_2"]):return false
    _handover(g)
    if not _sequence(g,["d0","d1","d2"]):return false
    for animal in g.creatures:
        _rescue(g,animal)
        if not _sequence(g,["h%d"%g.rescue_count(),"a_"+animal.get_meta("species")]):return false
    _portal(g)
    if not _sequence(g,["o7_0","o7_1","o7_3"]):return false
    return _expect(cuts==19 and g.chapter_complete and g.side_done,"incomplete CH7 scenario")

func _run() -> void:
    if not _inventory():
        push_error("QA_AUDIO FAIL | "+" | ".join(failures))
        quit(2)
        return
    if not await _gameplay() or not failures.is_empty():
        push_error("QA_AUDIO FAIL | "+" | ".join(failures))
        quit(3)
        return
    print("QA_AUDIO PASS 93 OGG / 19 CUTS / MUTE / RESUME")
    quit()

