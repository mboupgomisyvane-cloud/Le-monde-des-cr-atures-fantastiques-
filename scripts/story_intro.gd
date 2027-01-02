extends Node3D
signal intro_finished
const Models = preload("res://scripts/model_assets.gd")
@export_file("*.tscn") var next_scene_path := ""
@export var next_scene: PackedScene
@export var narration: AudioStream
@export var play_device_tts: bool = false

const LINES = [
    "Il était une fois, un monde semblable au nôtre…",
    "Mais ce monde était différent. Tous les animaux avaient mystérieusement changé et étaient devenus des créatures fantastiques possédant des pouvoirs extraordinaires.",
    "Un jour, un humain et plusieurs créatures furent aspirés dans ce monde étrange.",
    "À leur arrivée, ils découvrirent qu'ils étaient prisonniers et qu'il leur était impossible de retourner chez eux.",
    "Pour retrouver leur liberté, ils devront traverser dix mondes mystérieux.",
    "Dans chaque monde, ils devront explorer les environs, découvrir de nouvelles créatures, accomplir des missions et vaincre de puissants boss.",
    "Mais leur aventure ne sera pas facile. De nombreux dangers et mystères les attendent.",
    "Leur seul objectif : découvrir le secret de ce monde et trouver un moyen de rentrer chez eux.",
    "L'aventure commence maintenant…"
]
const TIMES = [0.0,4.5,15.0,22.0,30.0,36.0,49.0,57.0,66.0,71.0]
const WORLD_NAMES = ["La forêt des murmures","La rivière éternelle","Les quatre lieux hantés","La cité magique","Le désert mystique","Le domaine des dieux","La gare gigantesque","Le Royaume des Bonbons","L’usine du Père Noël","Le Sanctuaire de cristal"]
const Glen=preload("res://scripts/story_glen.gd")
const VISIONS=[
    "res://assets/rescue/biche.glb",
    "res://assets/rescue/pingouin.glb",
    "res://assets/glb/Hibou fantôme CH3.glb",
    "res://assets/glb/CH4-Paon-Enchante-Anime-Sans-Perte.glb",
    "res://assets/glb/CH5-Phenix-Solaire-Anime-Optimise.glb",
    "res://assets/glb/CH6-Pegase-Celeste-Anime.glb",
    "res://assets/glb/CH7-Lynx-des-Signaux-Anime.glb",
    "res://assets/ch8/dragon_fraise.glb",
    "res://assets/ch9/perroquet_jouets.glb",
    "res://assets/ch10/dragon_cristal_boss.glb"]
const TINTS=["#adee73","#6bd9fa","#c495ef","#f3ab53","#ff824a","#ffffce","#ffd274","#ffa7c5","#8cf8cb","#a9daff"]
const PREFS="user://cinema.cfg"
var glen:Glen
var vision:Node3D
var muted:=false
var full_track:=false
var waiting:=0.0
var speech_pending:=false
var voice_button:Button
var spoken:=false
var warm:OmniLight3D
var cue_fx:AudioStreamPlayer
var clock: float = 0.0
var line_index: int = -1
var shot: int = -1
var cam: Camera3D
var env: WorldEnvironment
var portal: Node3D
var group: Node3D
var sub: Label
var heading: Label
var shade: ColorRect
var cue: Label
var skip: Button
var finished: bool = false
var audio_player: AudioStreamPlayer
var tts_id: String = ""

func _ready() -> void:
    var prefs:=ConfigFile.new()
    if prefs.load(PREFS)==OK:muted=prefs.get_value("dialogue","mute",false)
    glen=Glen.new()
    add_child(glen)
    glen.build(false)
    group=glen.people
    portal=glen.arch
    env=WorldEnvironment.new()
    env.environment=glen.atmosphere
    add_child(env)
    cam=Camera3D.new()
    cam.current=true
    cam.near=.04
    add_child(cam)
    warm=OmniLight3D.new()
    warm.light_color=Color("#ffe3c3")
    warm.omni_range=6
    warm.light_energy=.55
    warm.position=Vector3(-1.1,1.3,-1.7)
    cam.add_child(warm)
    build_ui()
    cue_fx=AudioStreamPlayer.new()
    add_child(cue_fx)
    cue_fx.bus=&"SoundFX"
    cue_fx.volume_db=-24
    if ResourceLoader.exists("res://assets/cinema/intro.ogg"):
        cue_fx.stream=load("res://assets/cinema/intro.ogg")
        cue_fx.play()
    audio_player=AudioStreamPlayer.new()
    audio_player.bus=&"Voice"
    add_child(audio_player)
    AudioDirector.begin_cinema(self,audio_player)
    if L10n.language=="fr" and narration!=null:
        audio_player.stream=narration
    elif L10n.language=="fr" and ResourceLoader.exists("res://narration.ogg"):
        audio_player.stream=load("res://narration.ogg")
    full_track=audio_player.stream!=null
    if full_track and not muted:audio_player.play()
    update_frame()

func _mute() -> void:
    muted=not muted
    var cfg:=ConfigFile.new()
    cfg.set_value("dialogue","mute",muted)
    cfg.save(PREFS)
    _stop()
    if not muted:
        if full_track:audio_player.play(clock)
        else:speech_pending=true
    voice_button.text=L10n.display("Voix coupées" if muted else "Voix activées")

func _stop() -> void:
    audio_player.stop()
    if not tts_id.is_empty():DisplayServer.tts_stop()
    speech_pending=false
    spoken=false
    waiting=0

func _dialogue() -> void:
    if muted or full_track or not speech_pending:return
    var folder:="res://assets/dialogues/"+("" if L10n.language=="fr" else L10n.language+"/")
    var path:=folder+"late_"+String(LINES[line_index]).md5_text()+".ogg"
    if ResourceLoader.exists(path):
        audio_player.stream=load(path)
        audio_player.play()
        speech_pending=false
        return
    if (play_device_tts or L10n.language!="fr") and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        var voices:=L10n.voice_ids()
        if not voices.is_empty():
            tts_id=voices[0]
            DisplayServer.tts_speak(sub.text,tts_id,AudioDirector.voice_percent(95),1.0,1.0,line_index+1,true)
            spoken=true
            speech_pending=false
            return
        if clock-TIMES[line_index]<1.4:return
    var fallback := L10n.fallback_speech(String(LINES[line_index]))
    if fallback != null:
        audio_player.stream=fallback
        audio_player.play()
        speech_pending=false
        return
    voice_button.text=L10n.display("Sous-titres")
    speech_pending=false

func build_ui() -> void:
    var canvas:=CanvasLayer.new()
    add_child(canvas)
    var ctl:=Control.new()
    ctl.layout_direction=Control.LAYOUT_DIRECTION_LTR
    ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.add_child(ctl)
    var bar_top:=ColorRect.new()
    bar_top.color=Color(0.01,0.015,0.035,0.82)
    bar_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    bar_top.offset_bottom=47
    ctl.add_child(bar_top)
    var bar_bot:=ColorRect.new()
    bar_bot.color=Color(0.01,0.015,0.035,0.84)
    bar_bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bar_bot.offset_top=-142
    ctl.add_child(bar_bot)
    sub=Label.new()
    sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    sub.offset_left=90
    sub.offset_right=-90
    sub.offset_top=-124
    sub.offset_bottom=-24
    sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    sub.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    sub.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    sub.add_theme_font_size_override("font_size",27)
    sub.add_theme_color_override("font_color",Color("#f6f1e5"))
    ctl.add_child(sub)
    heading=Label.new()
    heading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    heading.offset_left=-560
    heading.offset_right=560
    heading.offset_top=-90
    heading.offset_bottom=90
    heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    heading.add_theme_font_size_override("font_size",60)
    heading.add_theme_color_override("font_color",Color("#fff0ba"))
    heading.add_theme_color_override("font_shadow_color",Color(0.04,0.03,0.12,1))
    heading.add_theme_constant_override("shadow_offset_x",4)
    heading.add_theme_constant_override("shadow_offset_y",5)
    ctl.add_child(heading)
    cue=Label.new()
    cue.position=Vector2(24,12)
    cue.add_theme_font_size_override("font_size",19)
    cue.add_theme_color_override("font_color",Color("#d7cba0"))
    ctl.add_child(cue)
    shade=ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color=Color(0,0,0,0)
    shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
    ctl.add_child(shade)
    skip=Button.new()
    skip.text=L10n.display("Passer ▶")
    skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    skip.offset_left=-122
    skip.offset_right=-14
    skip.offset_top=6
    skip.offset_bottom=40
    ctl.add_child(skip)
    skip.pressed.connect(finish)
    voice_button=Button.new()
    voice_button.text=L10n.display("Voix coupées" if muted else "Voix activées")
    voice_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    voice_button.offset_left=-296
    voice_button.offset_right=-134
    voice_button.offset_top=6
    voice_button.offset_bottom=40
    ctl.add_child(voice_button)
    voice_button.pressed.connect(_mute)
    heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
    sub.mouse_filter=Control.MOUSE_FILTER_IGNORE
    heading.add_theme_constant_override("outline_size",6)
    heading.add_theme_color_override("font_outline_color",Color("#101422b0"))
    cue.text=L10n.display("PROLOGUE   /   LA CLAIRIÈRE")

func _process(delta:float) -> void:
    if finished:return
    # Keep a slow voice engine from losing the last words of each line.
    var next:float=TIMES[line_index+1]
    var reading:=not full_track and (audio_player.playing or (spoken and DisplayServer.tts_is_speaking()))
    if reading and clock+delta>=next and waiting<8.0:
        waiting+=delta
        clock=next-.001
    else:
        clock+=delta
    update_frame()
    if clock>=TIMES[-1]:finish()

func _unhandled_input(event:InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):finish()

func update_frame() -> void:
    var ix:=0
    for k in LINES.size():
        if clock>=TIMES[k]:ix=k
    if ix!=line_index:
        if not full_track:_stop()
        line_index=ix
        sub.text=L10n.display(LINES[ix])
        speech_pending=true
    _dialogue()
    var current:=ix
    if clock>=66.0:current=15
    elif clock>=57.0:current=14
    elif clock>=30.0:current=4+mini(int((clock-30.0)/2.7),9)
    var start:float=TIMES[current] if current<4 else (30.0+(current-4)*2.7 if current<14 else (57.0 if current==14 else 66.0))
    var duration:float=TIMES[current+1]-start if current<4 else (2.7 if current<14 else (9.0 if current==14 else 5.0))
    if shot!=current:
        shot=current
        _cut()
    var t:=clampf((clock-start)/duration,0,1)
    var e:=smoothstep(0,1,t)
    var aim:=Vector3(0,1.1,0)
    var eye:=Vector3(1.7,1.6,4)
    var pulse:=Vector3(-1.0+.45*sin(clock*1.6),1.2+.22*sin(clock*2.65),1.08)
    var pull:=0.0
    var fade:=1.0-smoothstep(0,.29 if shot<4 else .18,clock-start)
    cam.fov=51.0
    match shot:
        0:
            # Drop out of the canopy into a tracking shot along the trail.
            group.position=Vector3(0,0,6.6-5.7*t)
            glen.act("walk",PI)
            eye=Vector3(3.2-5.2*e,7.9-6.46*e,10.45-5.16*e)
            aim=group.position+Vector3(0,1.06,-.68)
            pulse=group.position+Vector3(-.72,1.43+.23*sin(clock*4),-1)
            cam.fov=62.0-13.0*e
        1:
            group.position=Vector3(0,0,.9)
            glen.act("look_around" if t<.58 else "point",lerp_angle(-.72,-PI,smoothstep(.39,.69,t)))
            if t<.36:
                var u:=smoothstep(0,.36,t)
                eye=Vector3(-2.31+u*.88,.69+u*.14,3.8-u*.43)
                aim=Vector3(-.92,.68,.67)
            elif t<.62:
                var u:=smoothstep(.36,.62,t)
                eye=Vector3(-1.6+u*.65,1.65,2.4)
                aim=Vector3(-.07,1.40,.91)
            else:
                var u:=smoothstep(.62,1,t)
                eye=Vector3(.66+u*1.3,1.66+u*.5,2.64+u*.61)
                aim=Vector3(0,2.45,-5.7)
                cam.fov=58-9*u
            var open:=smoothstep(.52,.92,t)
            portal.scale=Vector3.ONE*maxf(.001,open)
            portal.position.y=2.8*(1.0-open)
            portal.visible=open>.01
            pulse=pulse.lerp(Vector3(0,3.2,-5.5),open)
            pull=open*.68
        2:
            var u:=smoothstep(.1,.94,t)
            glen.act("guard" if t<.31 else "fall",PI+.21*sin(t*PI))
            group.position=Vector3(.17*sin(t*TAU),2.3*u+sin(u*PI)*.5,.9-7.86*pow(u,1.65))
            group.rotation.z=sin(u*PI)*.19
            eye=Vector3(-4.3+3.8*e,1.5+e*1.8,4.2-5.9*e)
            aim=group.position+Vector3(0,1.32,-1.75*(1-u))
            cam.fov=62-16*e
            pulse=Vector3(-.6,.8,-.4).lerp(Vector3(0,3.2,-5.62),u)
            pull=.68+.32*e
            fade=maxf(fade,smoothstep(.83,.99,t))
        3:
            var u:=smoothstep(0,.16,t)
            group.position=Vector3(0,1.64*(1-u),-4.9+u*3.86)
            glen.act("fall" if t<.11 else ("land" if t<.29 else "look_around"),lerp_angle(0,PI,smoothstep(.38,.57,t)))
            var close:=smoothstep(.45,.84,t)
            portal.scale=Vector3.ONE*maxf(.002,1.0-close)
            portal.position.y=2.95*close
            portal.visible=close<.99
            if t<.46:
                eye=Vector3(2.71-2.95*t,1.6-t,4.31-5.63*t)
                aim=group.position+Vector3.UP*1.13
            else:
                eye=Vector3(-1.8-2.2*e,1.96+e*.93,2.87)
                aim=Vector3(0,1.94,-4.18)
            pull=.67*(1-close)
            pulse=pulse.lerp(Vector3(0,2.9,-5.4),1.0-close)
        14:
            glen.act("look_around" if t<.38 else "wave",-.49)
            group.position=Vector3(0,0,-.4)
            if t<.5:
                eye=Vector3(-1.5+t*1.5,1.24+t*.53,1.97)
                aim=Vector3(-.2,1.48,-.4)
            else:
                var u:=smoothstep(.5,1,t)
                glen.act("run",PI)
                group.position.z=-.4-4.04*u
                eye=Vector3(2.02-u*2.6,.75+1.6*u,3.9-3.57*u)
                aim=Vector3(0,1.4+u*.62,-3.96)
                pulse=Vector3(-.81,1.36,-1).lerp(Vector3(0,3.25,-5.7),u)
            pull=e
        15:
            eye=Vector3(0,2.75,3.6+e*3.4)
            aim=Vector3(0,3.15,-6)
            heading.modulate.a=smoothstep(.01,.27,t)
            fade=maxf(fade,smoothstep(.85,1.0,t))
            pull=1
        _:
            var number:=shot-4
            var sign_dir:float=1.0 if number%2==0 else -1.0
            eye=Vector3(sign_dir*(-2.02+3.55*e),1.26+.73*e,1.32-.46*e)
            cam.fov=52.-3.*e
            aim=Vector3(0,1.61,-4)
            if is_instance_valid(vision):
                vision.rotation.y=-.23*sign_dir+.32*sign_dir*e
                vision.position.z=-4.5+1.29*t
                if number in [2,4,5,7,8,9]:
                    vision.position.y=.43+sin(t*PI)*.34
                    aim.y=1.79
            pull=.9
            pulse=Vector3(cos(t*TAU)*1.6,1.91+sin(t*TAU),-3.2)
            heading.modulate.a=smoothstep(0,.14,t)*(1.0-smoothstep(.85,1.0,t))
            fade=maxf(fade,smoothstep(.94,1,t))
    if group.visible:
        for i in glen.pets.size():
            var pet:=glen.pets[i]
            var side:float=-1.0 if i==0 else 1.0
            pet.position=Vector3(side*(1.12-.43*pull),.018,.12-.46*pull)
            pet.rotation.y=PI if shot in [0,2] or (shot==14 and t>.5) else .28*side
    glen.fireflies(clock,50,pulse,pull)
    cam.position=eye
    cam.look_at(aim)
    shade.color=Color(.44,.81,1,fade) if (shot==2 and t>.8) or (shot==3 and t<.1) else Color(.015,.02,.036,fade)

func _cut() -> void:
    group.visible=shot<4 or shot==14
    group.rotation=Vector3.ZERO
    portal.visible=shot>=2
    portal.scale=Vector3.ONE
    portal.position=Vector3(0,0,-6)
    heading.text=L10n.display("")
    heading.modulate.a=1
    cue.text=L10n.display("PROLOGUE    /    JOHN")
    if is_instance_valid(vision):vision.queue_free()
    vision=null
    if shot in [2,3,14]:
        if ResourceLoader.exists("res://assets/cinema/rescue.ogg"):
            cue_fx.stream=load("res://assets/cinema/rescue.ogg")
            cue_fx.pitch_scale=.72 if shot==2 else 1.02
            cue_fx.play()
    for pet in glen.pets:
        Models.play_preferred(Models.animation_player(pet),["walk","run"] if shot in [0,14] else ["idle","repos"])
    if shot>=4 and shot<14:
        var n:=shot-4
        cue.text=L10n.display("LES DIX MONDES    /    %02d"%[n+1])
        heading.text=L10n.display(WORLD_NAMES[n])
        heading.offset_top=128
        heading.offset_bottom=207
        heading.add_theme_font_size_override("font_size",37)
        heading.add_theme_color_override("font_color",Color(TINTS[n]))
        var path:String=VISIONS[n]
        if ResourceLoader.exists(path):
            # A broad wingspan must not cause the aquatic auto-rotation in Models.attach.
            vision=Models.attach(glen,path,1.85 if n in [2,4,5,7,8,9] else 2.12)
            var bounds:AABB=vision.get_meta("display_bounds")
            vision.scale=Vector3.ONE*minf(1.,3.55/maxf(.1,maxf(bounds.size.x,bounds.size.z)))
            Models.play_preferred(Models.animation_player(vision),["idle","hover"] if n==7 else (["fly","hover","flap"] if n in [2,4,5,8,9] else ["walk","idle"]))
        else:
            # Development builds without the optional early asset pack still
            # show John in each chapter's outfit instead of an empty stage.
            group.show()
            group.position=Vector3(0,0,-3.9)
            glen.act("idle_weight_shift",.19)
            glen.Wardrobe.apply(glen.john,n+1)
        portal.light.light_color=Color(TINTS[n])
    elif shot==14:
        glen.Wardrobe.apply(glen.john,1)
        portal.light.light_color=Color("#60eaff")
    elif shot==15:
        cue.text=L10n.display("UNE AVENTURE D’YVANE")
        heading.offset_top=-112
        heading.offset_bottom=65
        heading.add_theme_font_size_override("font_size",58)
        heading.add_theme_color_override("font_color",Color("#fff0c7"))
        heading.text=L10n.display("LE MONDE DES\nCRÉATURES FANTASTIQUES")

func finish() -> void:
    if finished:return
    finished=true
    _stop()
    cue_fx.stop()
    AudioDirector.end_cinema(self)
    intro_finished.emit()
    if not next_scene_path.is_empty():
        get_tree().change_scene_to_file(next_scene_path)
    elif next_scene!=null:
        get_tree().change_scene_to_packed(next_scene)
    else:
        heading.text=L10n.display("L’aventure commence maintenant…")
        sub.text=L10n.display("")
        skip.text=L10n.display("Rejouer")
        skip.pressed.disconnect(finish)
        skip.pressed.connect(func():get_tree().reload_current_scene())

func _exit_tree() -> void:
    AudioDirector.end_cinema(self)
    if spoken and not tts_id.is_empty():DisplayServer.tts_stop()

