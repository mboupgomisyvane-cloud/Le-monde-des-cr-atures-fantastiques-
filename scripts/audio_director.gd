extends Node
const Immersion=preload("res://scripts/immersion_209.gd")
var foley:=Immersion.new()
## Centralised music, ambience, cinematics and spatial wildlife.
## No audio is downloaded at runtime; settings are independent of game saves.
const ROOT := "res://assets/audio207/"
const PREFS := "user://audio_mix.cfg"
const BUSES := [&"Music", &"Ambience", &"Voice", &"SoundFX"]
const AMBIENCES := ["forest","river","night","city","desert","mountain","station","candy","workshop","crystal","farm"]
const ANIMALS := {
    "oiseau":"bird","bird":"bird","colibri":"bird","canard":"duck","duck":"duck",
    "crapaud":"frog","grenouille":"frog","frog":"frog","cheval":"horse","horse":"horse",
    "loup":"wolf","wolf":"wolf","chat":"cat","cat":"cat","chèvre":"goat","chevre":"goat",
    "goat":"goat","hibou":"owl","chouette":"owl","owl":"owl"
}
const WORDS := {
    "fr":["Audio","Musique","Ambiance et météo","Voix","Effets et animaux","Retour"],
    "en":["Audio","Music","Ambience and weather","Voices","Effects and animals","Back"],
    "es":["Audio","Música","Ambiente y clima","Voces","Efectos y animales","Volver"],
    "ja":["オーディオ","音楽","環境音と天候","音声","効果音と動物","戻る"],
    "zh":["音频","音乐","环境与天气","语音","音效与动物","返回"],
    "ko":["오디오","음악","환경음과 날씨","음성","효과음과 동물","뒤로"],
    "ar":["الصوت","الموسيقى","أصوات البيئة والطقس","الأصوات","المؤثرات والحيوانات","رجوع"],
    "pt":["Áudio","Música","Ambiente e clima","Vozes","Efeitos e animais","Voltar"],
    "de":["Audio","Musik","Umgebung und Wetter","Stimmen","Effekte und Tiere","Zurück"]
}
var levels := [0.85, 0.85, 1.0, 0.85]
var chapter := 0
var world: Node3D
var hero: Node3D
var cinema_owner: Node
var cinema := false
var voice: AudioStreamPlayer
var music: Array[AudioStreamPlayer] = []
var environment: AudioStreamPlayer
var weather: AudioStreamPlayer
var music_index := 0
var requested_track := ""
var weather_name := ""
var weather_timer := 35.0
var weather_particles: CPUParticles3D
var fauna_clock := 8.0
var rng := RandomNumberGenerator.new()
var animal_players: Array[AudioStreamPlayer3D] = []
var sounds: Dictionary = {}
var settings_overlay: CanvasLayer
var playback_enabled := true

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    rng.randomize()
    add_child(foley)
    playback_enabled = DisplayServer.get_name() != "headless" or OS.get_environment("CHK_AUDIO_TEST")=="1"
    var cfg := ConfigFile.new()
    if cfg.load(PREFS) == OK:
        for i in range(BUSES.size()):
            levels[i] = clampf(float(cfg.get_value("mix", str(BUSES[i]), levels[i])),0.0,1.0)
    for i in range(BUSES.size()):
        if AudioServer.get_bus_index(BUSES[i]) < 0:
            AudioServer.add_bus()
            AudioServer.set_bus_name(AudioServer.bus_count-1,BUSES[i])
        _set_bus(i,levels[i])
    for i in range(2):
        music.append(_player(&"Music"))
    environment = _player(&"Ambience")
    weather = _player(&"Ambience")

func _player(bus: StringName) -> AudioStreamPlayer:
    var p := AudioStreamPlayer.new()
    p.bus = bus
    p.volume_db = -80.0
    add_child(p)
    return p

func _set_bus(i: int, gain: float) -> void:
    var idx := AudioServer.get_bus_index(BUSES[i])
    if idx < 0: return
    AudioServer.set_bus_mute(idx,gain <= 0.001)
    AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(gain,0.001)))

func set_volume(i: int, gain: float) -> void:
    if i < 0 or i >= BUSES.size(): return
    levels[i] = clampf(gain,0.,1.)
    _set_bus(i,levels[i])
    var cfg := ConfigFile.new()
    for j in range(BUSES.size()):
        cfg.set_value("mix",str(BUSES[j]),levels[j])
    cfg.save(PREFS)

func _stream(name: String, loop: bool) -> AudioStream:
    var key := name + (":loop" if loop else ":one")
    if sounds.has(key): return sounds[key] as AudioStream
    var path := ROOT+name+".ogg"
    if not ResourceLoader.exists(path): return null
    var stream := load(path) as AudioStreamOggVorbis
    if stream == null: return null
    stream = stream.duplicate() as AudioStreamOggVorbis
    stream.loop = loop
    sounds[key] = stream
    return stream

func _music_track(name: String) -> void:
    if name == requested_track: return
    requested_track = name
    if not playback_enabled: return
    var now := 1-music_index
    var stream := _stream(name,true)
    if stream == null: return
    music_index = now
    var p := music[now]
    p.stop()
    p.stream = stream
    p.volume_db = -80.0
    p.play()

func enter_chapter(owner: Node3D, number: int, player: Node3D) -> void:
    if number < 1 or number > 11: return
    foley.reset()
    world = owner
    hero = player
    chapter = number
    cinema_owner = null
    cinema = false
    voice = null
    _clear_animals()
    weather_timer = rng.randf_range(42.0,78.0)
    _set_weather("")
    _music_track("chapter_%02d"%chapter)
    environment.stop()
    environment.stream = _stream(AMBIENCES[chapter-1],true) if playback_enabled else null
    environment.volume_db = -80.
    if environment.stream != null: environment.play()
    fauna_clock = 5.0

func enter_menu() -> void:
    foley.reset()
    chapter = 0
    world = null
    hero = null
    cinema = false
    cinema_owner = null
    voice = null
    _clear_animals()
    _set_weather("")
    _music_track("chapter_01")

func begin_cinema(owner: Node, speech: AudioStreamPlayer) -> void:
    foley.silence()
    cinema_owner = owner
    cinema = true
    voice = speech
    _music_track("cinema")
    # Keep a generous speech margin even for device-side TTS.
    for p in music: p.volume_db = minf(p.volume_db,-29.)
    if environment: environment.volume_db = minf(environment.volume_db,-37.)
    if weather: weather.volume_db = minf(weather.volume_db,-40.)
    _clear_animals()

func end_cinema(owner: Node) -> void:
    if cinema_owner != owner: return
    cinema_owner = null
    cinema = false
    voice = null
    _music_track("chapter_%02d"%maxi(1,chapter))

func _voice_playing() -> bool:
    if is_instance_valid(voice) and voice.playing: return true
    if not cinema: return false
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        return DisplayServer.tts_is_speaking()
    return false

func _level(p: AudioStreamPlayer, target: float, dt: float, speed: float = 25.0) -> void:
    if not is_instance_valid(p): return
    p.volume_db = move_toward(p.volume_db,target,dt*speed)
    if target <= -79. and p.volume_db <= -79. and p.playing: p.stop()

func _process(dt: float) -> void:
    if not playback_enabled: return
    if cinema and not is_instance_valid(cinema_owner):
        cinema = false
        voice = null
        _music_track("chapter_%02d"%maxi(1,chapter))
    var speaking := _voice_playing() or foley.speaking()
    var fx := AudioServer.get_bus_index(&"SoundFX")
    if fx >= 0:
        var fx_target := linear_to_db(maxf(levels[3],0.001)) - (15.0 if cinema else 0.0)
        AudioServer.set_bus_volume_db(fx,move_toward(AudioServer.get_bus_volume_db(fx),fx_target,dt*80.0))
    var music_db := -15.0 if chapter == 0 else -11.0
    if cinema: music_db = -23.0 if not speaking else -29.0
    elif foley.speaking():music_db=-19.0
    for i in range(music.size()):
        _level(music[i],music_db if i==music_index else -80.,dt,80. if speaking else 30.)
    var valid_world := chapter > 0 and is_instance_valid(world) and world.is_inside_tree() and is_instance_valid(hero) and hero.is_inside_tree()
    if is_instance_valid(environment):
        _level(environment,-19. if valid_world and not cinema else (-40. if valid_world else -80.),dt,50.)
    if is_instance_valid(weather):
        _level(weather,-15. if valid_world and not cinema and weather_name!="" else (-43. if cinema and weather_name!="" else -80.),dt,55.)
    if not valid_world or cinema or get_tree().paused:
        foley.silence()
        if is_instance_valid(weather_particles): weather_particles.emitting = false
        return
    if is_instance_valid(weather_particles):
        weather_particles.global_position = hero.global_position + Vector3(0,7.5,0)
        weather_particles.emitting = weather_name in ["rain","storm","snow"]
    foley.tick(dt,world,hero,chapter)
    _weather_tick(dt)
    fauna_clock -= dt
    if fauna_clock <= 0.:
        fauna_clock = rng.randf_range(9.,19.)
        _animal_nearby()

func _weather_tick(dt: float) -> void:
    if not playback_enabled: return
    # No rain in interior levels. Ambient desert and mountain winds remain local.
    if chapter not in [1,2,3,4,6,11]: return
    weather_timer -= dt
    if weather_timer > 0.0: return
    if weather_name == "":
        _set_weather("snow" if chapter==6 else ("storm" if chapter==3 and rng.randf()<0.45 else "rain"))
        weather_timer = rng.randf_range(24.,38.)
    else:
        _set_weather("")
        weather_timer = rng.randf_range(70.,125.)

func _set_weather(kind: String) -> void:
    weather_name = kind
    if not is_instance_valid(weather): return
    if kind.is_empty():
        if is_instance_valid(weather_particles): weather_particles.emitting = false
        return
    weather.stream = _stream(kind,true)
    if weather.stream != null:
        weather.volume_db = -80.0
        weather.play()
    if kind not in ["rain","storm","snow"] or not is_instance_valid(world): return
    if not is_instance_valid(weather_particles):
        var drops := CPUParticles3D.new()
        drops.name = "AudioWeatherRain"
        drops.amount = 150 if kind=="snow" else 190
        drops.lifetime = 3.2 if kind=="snow" else 1.0
        drops.local_coords = false
        drops.emitting = false
        drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        drops.emission_box_extents = Vector3(10.,0.4,10.)
        drops.direction = Vector3(0.,-1.,0.)
        drops.spread = 5.
        drops.gravity = Vector3(0.,-.7,0.) if kind=="snow" else Vector3(0.,-14.,0.)
        drops.initial_velocity_min = .7 if kind=="snow" else 6.
        drops.initial_velocity_max = 1.6 if kind=="snow" else 8.
        var drop := BoxMesh.new()
        drop.size = Vector3(.045,.045,.045) if kind=="snow" else Vector3(.012,.28,.012)
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        material.albedo_color = Color(.68,.81,.94,.46)
        drop.material = material
        drops.mesh = drop
        world.add_child(drops)
        weather_particles = drops
    weather_particles.global_position = hero.global_position+Vector3(0.,7.5,0.)
    weather_particles.emitting = true

func _animal_name(node: Node3D) -> String:
    if node.has_meta("ambient_sound"):return str(node.get_meta("ambient_sound"))
    var n := (str(node.name)+" "+str(node.get_meta("species",""))+" "+str(node.get_meta("source_glb",""))).to_lower()
    for key in ANIMALS:
        if n.contains(key): return ANIMALS[key]
    return ""

func _animal_nearby() -> void:
    var available: Array[Node3D] = []
    for n in get_tree().get_nodes_in_group("ambient_fauna"):
        if n is Node3D and n.is_visible_in_tree() and n.global_position.distance_to(hero.global_position)<25. and _animal_name(n)!="":
            available.append(n)
    if available.is_empty(): return
    var chosen: Node3D = available[rng.randi_range(0,available.size()-1)]
    play_animal(chosen,_animal_name(chosen))

func play_animal(anchor: Node3D, kind: String) -> void:
    if not playback_enabled or cinema or not is_instance_valid(anchor) or animal_players.size()>=2: return
    var sound := _stream(kind,false)
    if sound == null: return
    var p := AudioStreamPlayer3D.new()
    p.bus = &"SoundFX"
    p.stream = sound
    p.volume_db = -15.
    p.max_distance = 30.
    p.unit_size = 5.
    p.pitch_scale = rng.randf_range(.94,1.06)
    anchor.add_child(p)
    animal_players.append(p)
    p.finished.connect(func():
        animal_players.erase(p)
        if is_instance_valid(p): p.queue_free())
    p.tree_exited.connect(func(): animal_players.erase(p))
    p.play()

func _clear_animals() -> void:
    for p in animal_players.duplicate():
        if is_instance_valid(p):
            p.stop()
            p.queue_free()
    animal_players.clear()

func voice_percent(base: int) -> int:
    return roundi(base * levels[2])

func audio_label(index: int) -> String:
    var lang := str(get_node("/root/L10n").language).get_slice("-",0)
    return WORDS.get(lang,WORDS.en)[index]

func show_settings(parent: Node) -> void:
    if is_instance_valid(settings_overlay): return
    settings_overlay = CanvasLayer.new()
    settings_overlay.layer = 38
    settings_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    parent.add_child(settings_overlay)
    var shade := ColorRect.new()
    shade.color = Color(.015,.035,.09,.98)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    settings_overlay.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    settings_overlay.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(640,450)
    center.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation",12)
    panel.add_child(box)
    var title := Label.new()
    title.text = audio_label(0)
    title.add_theme_font_override("font", get_node("/root/L10n").font())
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",32)
    box.add_child(title)
    for i in range(BUSES.size()):
        var label := Label.new()
        label.text = audio_label(i+1)+"  •  %d%%"%roundi(levels[i]*100.)
        label.add_theme_font_size_override("font_size",23)
        label.add_theme_font_override("font", get_node("/root/L10n").font())
        box.add_child(label)
        var slider := HSlider.new()
        slider.min_value = 0.
        slider.max_value = 1.
        slider.step = .05
        slider.value = levels[i]
        slider.custom_minimum_size = Vector2(580,38)
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        box.add_child(slider)
        slider.value_changed.connect(func(value: float):
            label.text = audio_label(i+1)+"  •  %d%%"%roundi(value*100.)
            set_volume(i,value))
    var close := Button.new()
    close.text = audio_label(5)
    close.add_theme_font_override("font", get_node("/root/L10n").font())
    close.custom_minimum_size.y = 56
    box.add_child(close)
    close.pressed.connect(func():
        if is_instance_valid(settings_overlay): settings_overlay.queue_free()
        settings_overlay = null)

func effect(anchor:Node3D,kind:String)->void:
    if playback_enabled and not cinema and chapter>0 and is_instance_valid(hero):foley.play_fx(anchor,kind,hero)

func stop_all() -> void:
    if is_instance_valid(foley):foley.reset()
    _clear_animals()
    for p in music:
        if is_instance_valid(p):
            p.stop()
            p.stream=null
    for p in [environment,weather]:
        if is_instance_valid(p):
            p.stop()
            p.stream=null
    sounds.clear()
    requested_track=""

func _exit_tree() -> void:
    stop_all()

