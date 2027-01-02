extends Node
# All shots use the current 3D world. Only input, combat and rescue AI are suspended.
const Lines=preload("res://scripts/film_lines.gd")
const Models=preload("res://scripts/model_assets.gd")
const FX=preload("res://scripts/creature_visuals.gd")
const PREFS="user://cinema.cfg"
const VIEWS=[
    [Vector3(-7,6,215),Vector3(-4,1.4,208),Vector3(-3,4,-224),Vector3(0,2.4,-230)],
    [Vector3(16,16,298),Vector3(0,6,278),Vector3(3,9,-287),Vector3(0,7,-300)],
    [Vector3(5,9,258),Vector3(0,3,226),Vector3(0,5,-262),Vector3(0,2.5,-286)],
    [Vector3(-14,12,198),Vector3(0,3,172),Vector3(5,7,-220),Vector3(0,5,-244)],
    [Vector3(17,13,103),Vector3(38,1.8,85),Vector3(0,7,-135),Vector3(0,3,-155)],
    [Vector3(-21,12,137),Vector3(-44,5,115.9),Vector3(0,37,-126),Vector3(0,34,-153)],
    [Vector3(0,5,142),Vector3(0,10,93),Vector3(4,7,-133),Vector3(0,4,-155)]]
const COLORS=["#bde98b","#8ee1ff","#d2b1ff","#ffcb85","#ffe49a","#c4e7ff","#ffd68a","#ffa8ce","#90ebd3","#acdfff"]
var g
var active:=false
var kind:=""
var enabled:=true
var muted:=false
var camera:Camera3D
var subtitle:Label
var speaker:Label
var title:Label
var mute_button:Button
var shade:ColorRect
var bar:ColorRect
var layer:CanvasLayer
var cue:AudioStreamPlayer
var audio_player:AudioStreamPlayer
var actor:Node3D
var old_camera:Camera3D
var hidden:Array[Node]=[]
var pose:=0.0
var hero_before:=Vector3.ZERO
var posed_ending:=false
var seal_mats:Array[StandardMaterial3D]=[]
var old_mouse:int
var rows:Array=[]
var idx:=-1
var timer:=0.0
var total:=0.0
var hold:=0.0
var tts_started:=false
var voiced:=false
var native_voice:=false
var wait_voice:=0.0
var origin:Vector3
var focus:Vector3
var scale_ref:=1.0
var flash:Node3D
var seal:Node3D
var current_key:=""

var chapter_no:=1
var key_light:OmniLight3D
var speaker_pose:Transform3D
var iris:ColorRect
var binding:Skeleton3D
var jaw:=-1
var jaw_rest:=Quaternion.IDENTITY

func setup(game,number:int=0) -> void:
    chapter_no=number if number>0 else int(game.chapter)
    g=game
    enabled=OS.get_environment("CHK_SKIP_FILMS")!="1"
    if not enabled: return
    var cfg:=ConfigFile.new()
    if cfg.load(PREFS)==OK: muted=cfg.get_value("dialogue","mute",false)
    audio_player=AudioStreamPlayer.new()
    audio_player.bus=&"Voice"
    audio_player.volume_db=-1.5
    add_child(audio_player)
    cue=AudioStreamPlayer.new()
    cue.bus=&"SoundFX"
    cue.volume_db=-24.0
    add_child(cue)
    layer=CanvasLayer.new()
    layer.layer=45
    add_child(layer)
    var base:=Control.new()
    base.layout_direction=Control.LAYOUT_DIRECTION_LTR
    layer.add_child(base)
    base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    base.mouse_filter=Control.MOUSE_FILTER_STOP
    var accent:=Color(COLORS[chapter_no-1])
    # Keep the picture bright at centre; soft optical falloff behind the typography.
    iris=_rect(base,0,0,1,1,0,0,0,0,Color.WHITE)
    var lens:=ShaderMaterial.new()
    var shader:=Shader.new()
    shader.code="""shader_type canvas_item;
void fragment() {
    vec2 p = UV - vec2(.5,.46);
    float v = dot(p,p);
    COLOR = vec4(.008,.015,.045,.30*smoothstep(.07,.53,v));
}"""
    lens.shader=shader
    iris.material=lens
    var _top:=_rect(base,0,0,1,0,0,0,0,62,Color("#080e1bee"))
    title=_label(base,0,0,1,0,35,0,-353,64,21,accent)
    title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
    title.clip_text=true
    var _bottom:=_rect(base,0,1,1,1,0,-124,0,0,Color("#080e1bf0"))
    speaker=_label(base,0,1,1,1,32,-122,-32,-87,19,accent)
    subtitle=_label(base,0,1,1,1,60,-94,-60,-8,26,Color("#fff9ee"))
    subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    var _rail:=_rect(base,0,1,1,1,0,-125,0,-122,Color("#1a3b46"))
    bar=_rect(base,0,1,0,1,0,-125,0,-122,accent)
    mute_button=_button(base,-325,-165,"")
    mute_button.pressed.connect(_mute)
    var skip_button:=_button(base,-151,-15,"Passer  ›")
    skip_button.pressed.connect(skip)
    shade=_rect(base,0,0,1,1,0,0,0,0,Color.BLACK)
    layer.hide()
    set_process_input(false)

func _attach(parent:Control,n:Control,l:float,t:float,r:float,b:float,x:float,y:float,u:float,v:float) -> void:
    parent.add_child(n)
    n.anchor_left=l
    n.anchor_top=t
    n.anchor_right=r
    n.anchor_bottom=b
    n.offset_left=x
    n.offset_top=y
    n.offset_right=u
    n.offset_bottom=v
    n.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _rect(parent:Control,l:float,t:float,r:float,b:float,x:float,y:float,u:float,v:float,col:Color) -> ColorRect:
    var n:=ColorRect.new()
    n.color=col
    _attach(parent,n,l,t,r,b,x,y,u,v)
    return n

func _label(parent:Control,l:float,t:float,r:float,b:float,x:float,y:float,u:float,v:float,size:int,col:Color) -> Label:
    var n:=Label.new()
    n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    n.add_theme_font_size_override("font_size",size)
    n.add_theme_color_override("font_color",col)
    _attach(parent,n,l,t,r,b,x,y,u,v)
    return n

func _button(parent:Control,l:int,r:int,caption:String) -> Button:
    var b:=Button.new()
    _attach(parent,b,1,0,1,0,l,6,r,59)
    b.text=L10n.display(caption)
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",19)
    b.mouse_filter=Control.MOUSE_FILTER_STOP
    var style:=StyleBoxFlat.new()
    style.bg_color=Color("#18263e")
    style.border_color=Color("#46556c")
    style.set_border_width_all(1)
    style.set_corner_radius_all(7)
    b.add_theme_stylebox_override("normal",style)
    return b

func _mute() -> void:
    muted=not muted
    var cfg:=ConfigFile.new()
    cfg.set_value("dialogue","mute",muted)
    cfg.save(PREFS)
    _stop_audio()
    if not muted: timer=0.0
    _sound_label()

func _sound_label() -> void:
    mute_button.text=L10n.display("Voix coupées" if muted else "Voix activées")

func _input(e:InputEvent) -> void:
    if active and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept") or (e is InputEventKey and e.pressed and e.keycode==KEY_SPACE)):
        get_viewport().set_input_as_handled()
        skip()

func _is_rescue()->bool:
    return kind in ["rescue","bonus_rescue"]

func play(event:String,subject:Node3D=null,_on_end:Callable=Callable(),_words:String="") -> void:
    if active or not enabled: return
    active=true
    AudioDirector.begin_cinema(self,audio_player)
    kind=event
    actor=subject
    idx=-1
    total=0.0
    var ch:int=g.chapter
    var name_ch:String=g.NAMES[ch-1]
    title.text=L10n.display("CHAPITRE %d    /    %s"%[ch,name_ch.to_upper()])
    var narration:="Narratrice"
    rows.clear()
    if kind in ["intro","rescue","outro","bonus_rescue"]:
        cue.stream=load("res://assets/cinema/"+("rescue" if kind=="bonus_rescue" else kind)+".ogg")
        cue.pitch_scale=1.0+.022*(ch-4)
        cue.play()
    match kind:
        "quest":
            var line:String=String(g.message).split(" +")[0].split(" (ancienne")[0]
            line=line.split(" : ")[-1].split(" — ")[-1]
            var label:String=["Eldrin","Fée","Fantôme mystérieux","Architecte","Guide du désert","Théon","Conducteur"][ch-1]
            # A quest can have several lines for the same state (first visit,
            # hint, reward, post-reward). Never play a stale clip over new text.
            var key:="q%d_%d"%[ch,int(g.side_done)]
            if (g.side_done and not " +" in g.message and not " (ancienne" in g.message) or (ch==2 and g.side_done):
                key+="_again"
            rows.append([key,label,line])
        "intro":
            for k in range(3): rows.append(["i%d_%d"%[ch,k],narration,Lines.INTRO[ch-1][k]])
        "outro":
            title.text=L10n.display("CHAPITRE %d    /    MONDE LIBÉRÉ"%ch)
            for k in [0,1 if g.side_done else 2,3]:
                rows.append(["o%d_%d"%[ch,k],narration,Lines.OUTRO[ch-1][k]])
        "rescue":
            var rank:=clampi(int(g.replay.get("rank",g.rescue_count())),1,5)
            title.text=L10n.display("%s    /    %d SUR 5"%[String(actor.name).to_upper(),rank])
            rows.append(["h%d"%rank,"John",Lines.HERO[rank-1]])
            var key:String=actor.get_meta("species")
            rows.append(["a_"+key,String(actor.name),Lines.THANKS[key]])
        "bonus_rescue":
            title.text=L10n.display("CRABE DE LA RIVIÈRE    /    LIBÉRATION")
            rows.append(["h1","John",Lines.HERO[0]])
            rows.append(["a_crabe","Crabe","Merci, John ! Je peux enfin rejoindre mes amis dans la rivière."])
        "departure":
            title.text=L10n.display("LA GARE GIGANTESQUE    /    LE LEVIER PERDU")
            for k in range(3): rows.append(["d%d"%k,"John",Lines.DEPART[k]])
            rows.append(["q7_1","Conducteur","L’Express et le train rouge reprennent du service !"])
    old_camera=get_viewport().get_camera_3d()
    old_mouse=Input.mouse_mode
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    for child in g.get_children():
        if child is CanvasLayer and child.visible:
            hidden.append(child)
            child.hide()
    for label in g.find_children("*","Label3D",true,false):
        if label.visible and not label.is_in_group("station_sign"):
            if label.is_ancestor_of(g.world_root) or g.world_root.is_ancestor_of(label): continue
            hidden.append(label)
            label.hide()
    g.player.set_physics_process(false)
    g.player.set_process_unhandled_input(false)
    g.player.velocity=Vector3.ZERO
    if is_instance_valid(g.mobile_controls):
        g.mobile_controls.clear_all()
        g.mobile_controls.set_process_input(false)
    pose=g.player.visual.rotation.y
    hero_before=g.player.global_position
    posed_ending=kind=="outro" and is_instance_valid(g.portal)
    if posed_ending:
        var exit:Vector3=g.portal.global_position
        var position:Vector3=g.builder.place(exit.x,exit.z+4.0)
        g.player.global_position=position+Vector3.UP*.13
        g.player.visual.rotation.y=.0
    if kind=="quest":
        speaker_pose=g.npc.global_transform
        var greet:Vector3=g.player.global_position-g.npc.global_position
        if Vector2(greet.x,greet.z).length()>.01:
            g.npc.global_rotation=Vector3(0,atan2(greet.x,greet.z),0)
            g.player.visual.rotation.y=atan2(-greet.x,-greet.z)
        if ch in [1,2,4] or (ch==7 and g.side_done):
            Models.play_preferred(Models.animation_player(g.npc),["quest_greeting","talk","dialogue","wave","point"],false)
    if _is_rescue():
        var face:Vector3=actor.global_position-g.player.global_position
        if face.length()>.02: g.player.visual.rotation.y=atan2(face.x,face.z)
        Models.play_preferred(g.player.anim,["zz_hero_motion/reach_right","wave","talk","salut","idle","repos"])
        _release_fx()
    else:
        Models.play_preferred(g.player.anim,["idle","repos"])
    camera=Camera3D.new()
    camera.near=.055
    add_child(camera)
    camera.make_current()
    _lamp()
    layer.show()
    _sound_label()
    set_process_input(true)
    next_line()
    _shot(0.0)

func _stop_audio() -> void:
    if is_instance_valid(audio_player): audio_player.stop()
    if native_voice: DisplayServer.tts_stop()
    native_voice=false
    tts_started=false
    voiced=false
    wait_voice=0

func _speak() -> void:
    if muted or voiced: return
    var folder:="res://assets/dialogues/"+("" if L10n.language=="fr" else L10n.language+"/")
    var path:=folder+current_key+".ogg"
    if chapter_no>=8 or kind=="quest" or current_key=="q7_1":
        var dubbing:=folder+"late_"+String(rows[idx][2]).md5_text()+".ogg"
        if ResourceLoader.exists(dubbing):path=dubbing
    if ResourceLoader.exists(path):
        var stream:=load(path) as AudioStream
        if stream:
            _sound_label()
            audio_player.stream=stream
            hold=maxf(1.7,stream.get_length()+.38)
            audio_player.play()
            voiced=true
            return
    if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        if _fallback_speech():return
        voiced=true
        mute_button.text=L10n.display("Sous-titres")
        return
    # Some Android TTS engines return their voice list asynchronously at startup.
    var voices:=L10n.voice_ids()
    if voices.is_empty():
        if timer<1.6:
            wait_voice=timer+.18
            return
        if _fallback_speech():return
        voiced=true
        mute_button.text=L10n.display("Sous-titres")
        return
    var role:=2 if current_key.begins_with("a_") else (1 if String(rows[idx][1]).to_upper()=="JOHN" else (0 if String(rows[idx][1]).to_upper()=="NARRATRICE" else 3))
    var pitch:float=[1.0,.94,1.12,[.87,1.12,.92,.99,.90,.96,.91,1.04,.82,.86][chapter_no-1]][role]
    if String(rows[idx][1]).to_upper()=="LE TISSEUR":pitch=.95
    var voice:String=voices[role%voices.size()]
    _sound_label()
    DisplayServer.tts_speak(subtitle.text,voice,AudioDirector.voice_percent(97),pitch,1.0,idx+1,true)
    native_voice=true
    voiced=true

func _fallback_speech() -> bool:
    var stream := L10n.fallback_speech(String(rows[idx][2]))
    if stream == null:return false
    _sound_label()
    audio_player.stream=stream
    hold=maxf(1.7,stream.get_length()+.38)
    audio_player.play()
    voiced=true
    return true

func next_line() -> void:
    if not active: return
    _stop_audio()
    _reset_face()
    idx+=1
    if idx>=rows.size():
        skip()
        return
    timer=0
    current_key=rows[idx][0]
    subtitle.text_direction=Control.TEXT_DIRECTION_RTL if L10n.is_rtl() else Control.TEXT_DIRECTION_AUTO
    speaker.text_direction=subtitle.text_direction
    speaker.text=L10n.display(String(rows[idx][1]).to_upper())
    subtitle.text=L10n.display(rows[idx][2])
    hold=clampf(subtitle.text.length()/15.2+.65,2.25,8.0)
    shade.color=Color(0,0,0,1.0 if idx==0 else .44)
    if chapter_no<8 and _is_rescue() and idx==1:
        var ap:=Models.animation_player(actor.get_meta("model"))
        Models.play_preferred(ap,["rescue_joy","happy","joie","gentle_bow","look","jump","idle","repos"])
    _prepare_shot()
    if chapter_no<8 and kind=="intro" and idx==2:_bind_face(g.npc)
    if kind=="quest": _bind_face(actor)
    elif kind=="departure" and idx==3:_bind_face(g.npc)
    elif _is_rescue() and idx==0:_bind_face(g.player.visual)
    elif _is_rescue() and idx==1:
        _bind_face(actor)
        Models.play_preferred(g.player.anim,["wave","idle_breath","idle"],false)
    _shot(0.0)

func step(dt:float) -> void:
    if not active: return
    timer+=dt
    total+=dt
    if timer>=maxf(.14,wait_voice): _speak()
    var talking:=native_voice and DisplayServer.tts_is_speaking()
    if talking: tts_started=true
    # Some phone voice engines report a voice but fail to start an utterance.
    if native_voice and not tts_started and timer>1.90 and not L10n.language=="fr":
        DisplayServer.tts_stop()
        native_voice=false
        _fallback_speech()
    if tts_started and not talking and timer>1.3: hold=minf(hold,timer+.26)
    var v:=clampf(timer/hold,0.0,1.0)
    bar.anchor_right=(float(idx)+v)/rows.size()
    shade.color.a=1.0-smoothstep(0,.27 if idx==0 else .115,timer)
    _shot(v)
    _speak_pose(talking or audio_player.playing)
    if _is_rescue() and is_instance_valid(seal): _sparkles()
    if timer>=hold and (not (talking or audio_player.playing) or timer>hold+6.0):
        next_line()

func _prepare_shot() -> void:
    var view:Array=VIEWS[g.chapter-1]
    if kind=="intro" and idx==0:
        origin=view[0]
        focus=view[1]
    elif kind=="outro" and idx==2:
        # Aim at the actual gate, including elevated levels and imported terrain.
        focus=g.portal.global_position+Vector3.UP*2.7
        origin=_clear(focus,Vector3(-3.4,1.0,10.8))
        g.player.visual.rotation.y=PI
        Models.play_preferred(g.player.anim,["walk","marche"])
    elif kind=="intro" and idx==1:
        var target:Node3D=g.creatures[0]
        if is_instance_valid(g.wolf): target=g.wolf
        var big:bool=target==g.wolf
        _portrait(target,3.8 if big else float(target.get_meta("animal_height",2.0)),1.0)
    elif _is_rescue():
        var h:float=actor.get_meta("animal_height",1.6)
        var model:Node3D=actor.get_meta("model")
        var bounds:=Models.mesh_bounds(model)
        scale_ref=maxf(h,maxf(bounds.size.z,bounds.size.x)*.78)
        focus=model.to_global(bounds.get_center()) if bounds.size.y>.1 else actor.global_position+Vector3.UP*h*.55
        if idx==0:
            var other:Vector3=g.player.global_position+Vector3.UP*1.22
            var dir:=focus-other
            dir.y=0
            var side:=dir.normalized().cross(Vector3.UP)
            if side.length()<.1: side=Vector3.RIGHT
            focus=focus.lerp(other,.46)
            var back:=maxf(maxf(3.5,scale_ref*1.85),dir.length()*1.25)
            # Use a front three-quarter angle, with an unobstructed view of both actors.
            var frontal:Vector3=model.global_basis.z.normalized()
            origin=_clear(focus,(side*.79+frontal*.55).normalized()*back+Vector3.UP*back*.19)
        else:
            origin=_clear(focus,Vector3(.34,.20,1.0)*maxf(2.0,scale_ref*1.90))
    elif kind=="outro" and idx==0:
        var player_pos:Vector3=g.player.global_position
        focus=player_pos+Vector3.UP*1.24
        origin=_clear(focus,Vector3(2.25,1.03,4.6))
    else:
        _portrait(g.npc,1.85,-1.0)
        if kind=="quest" or (kind=="outro" and g.side_done):
            focus+=Vector3.UP*.24
            var offset:=Vector3(-.84,.12,2.50)
            if kind=="quest":offset=Vector3(-1.36,.15,2.16).rotated(Vector3.UP,g.npc.global_rotation.y)
            origin=_clear(focus,offset)
            var head:Vector3=g.player.visual.global_position+Vector3.UP*1.28
            if g.player.visual.visible and Geometry3D.get_closest_point_to_segment(head,origin,focus).distance_to(head)<.59:
                hidden.append(g.player.visual)
                g.player.visual.hide()
        var ap:=Models.animation_player(g.npc)
        if kind!="quest" and ap:
            Models.play_preferred(ap,["quest_greeting","wave","salut","look","idle"],false)

func _portrait(subject:Node3D,h:float,sign_x:float) -> void:
    focus=subject.global_position+Vector3.UP*h*.57
    origin=_clear(focus,Vector3(sign_x*.32,.19,1)*h*1.96)

func _clear(aim:Vector3,offset:Vector3) -> Vector3:
    var space:=camera.get_world_3d().direct_space_state
    var best:=Vector3.ZERO
    for angle in [0.0,-.57,.57,-1.22,1.22,PI]:
        var v:=offset.rotated(Vector3.UP,angle)
        var ray:=PhysicsRayQueryParameters3D.create(aim,aim+v,1,[g.player.get_rid()])
        var hit:=space.intersect_ray(ray)
        if hit.is_empty(): return aim+v
        var vec:Vector3=hit.position-aim
        if vec.length()>best.length(): best=vec
    return aim+best.normalized()*maxf(.75,best.length()-.32) if best.length()>.01 else aim+offset

func _shot(t:float) -> void:
    var ease:=smoothstep(0.0,1.0,t)
    var aim:=focus
    var eye:=origin.lerp(focus,.145*ease)
    camera.fov=55.0
    if kind=="departure":
        var station=g.builder.station
        camera.fov=58.0
        if idx==0:
            eye=g.npc.global_position+Vector3(-2.2,2.1,3.8)
            aim=g.npc.global_position+Vector3(.45,1.05,0)
        elif idx==1:
            aim=station.special_train.global_position+Vector3.UP*2.1
            eye=Vector3(13,3,112)
        elif idx==2:
            aim=station.red_train.global_position+Vector3.UP*2.0
            eye=station.red_train.global_position+Vector3(5.1,3.8,12.0)
        else:
            aim=g.npc.global_position+Vector3.UP*1.31
            eye=aim+Vector3(-1.15+.45*ease,.22,2.88-.45*ease)
            camera.fov=49.0
    elif kind=="intro" and idx==0:
        camera.fov=62.0-10.0*ease
        eye=aim+(eye-aim).rotated(Vector3.UP,(ease-.5)*.28)
        eye.y+=2.6*(1.0-ease)
    elif kind=="outro" and idx==2:
        camera.fov=58.0-9.0*ease
        eye=aim+(origin-aim).rotated(Vector3.UP,ease*.34)*(1.0-.49*ease)
        eye.y-=ease*.80
        if posed_ending:
            var exit:Vector3=g.portal.global_position
            g.player.global_position=g.builder.place(exit.x,exit.z+4.0-3.85*t)+Vector3.UP*.13
        _gate_fade(t)
    elif _is_rescue():
        eye=aim+(eye-aim).rotated(Vector3.UP,(ease-.5)*.36)*(1.0-.12*ease)
        if idx==0:
            camera.fov=57.0-7.0*ease
        else:
            camera.fov=50.0-4.0*ease
            aim.y+=ease*.06
    else:
        eye=aim+(eye-aim).rotated(Vector3.UP,(ease-.5)*.31)
        aim.y+=ease*.09
        camera.fov=52.0-3.0*ease
    _frame(eye,aim)

func _lamp() -> void:
    key_light=OmniLight3D.new()
    key_light.light_color=Color("#ffe6c2")
    key_light.omni_range=4.8
    key_light.light_energy=.34
    camera.add_child(key_light)
    key_light.position=Vector3(-1.35,1.40,-1.15)

func _frame(eye:Vector3,aim:Vector3) -> void:
    camera.global_position=eye
    if eye.distance_to(aim)>.01: camera.look_at(aim)
    if is_instance_valid(key_light):key_light.visible=eye.distance_to(aim)<6.0

func _gate_fade(t:float) -> void:
    if t>.83:
        shade.color=Color(.55,.89,1.0,smoothstep(.83,1.0,t))

# Restrained jaw motion, only while a voice is audible and only on a compatible rig.
func _bind_face(target:Node3D) -> void:
    _reset_face()
    if not is_instance_valid(target):return
    for sk in target.find_children("*","Skeleton3D",true,false):
        var bone:int=sk.find_bone("Jaw")
        if bone<0:continue
        binding=sk
        jaw=bone
        jaw_rest=binding.get_bone_pose_rotation(jaw)
        return

func _speak_pose(audible:bool) -> void:
    if not is_instance_valid(binding) or jaw<0:return
    var u:=maxf(0.0,sin(timer*23.0+.45*sin(timer*12.2))*.65+.35)
    binding.set_bone_pose_rotation(jaw,jaw_rest*Quaternion(Vector3.RIGHT,.095*u if audible else 0.0))

func _reset_face() -> void:
    if is_instance_valid(binding) and jaw>=0:binding.set_bone_pose_rotation(jaw,jaw_rest)
    jaw=-1
    binding=null

func _release_fx() -> void:
    var original:=actor.get_node_or_null("Sceau") as Node3D
    seal=original.duplicate() as Node3D if is_instance_valid(original) else Node3D.new()
    actor.add_child(seal)
    seal.show()
    seal_mats.clear()
    # Make the luminous fragments translucent; keep the creature visible behind them.
    for child in seal.get_children():
        if child is MeshInstance3D and child.material_override is StandardMaterial3D:
            var mat:=child.material_override.duplicate() as StandardMaterial3D
            mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            var tone:=mat.albedo_color
            tone.a=.42
            mat.albedo_color=tone
            mat.emission_energy_multiplier=.45
            child.material_override=mat
            seal_mats.append(mat)
            if child.mesh is SphereMesh: child.scale*=.53
    flash=Node3D.new()
    actor.add_child(flash)
    var light:=OmniLight3D.new()
    light.light_color=Color(COLORS[chapter_no-1])
    light.omni_range=5
    light.light_energy=0.0
    flash.add_child(light)
    var mat:=FX.material(Color("#ffd889"),.7)
    for i in range(25):
        FX.ball(flash,Vector3.ZERO,Vector3(.036,.105,.036),mat,true)
    _sparkles()

func _sparkles() -> void:
    var p:=clampf(total/1.65,0,1)
    seal.rotation.y=TAU*p
    seal.scale=Vector3.ONE*maxf(.01,(1.0+.12*sin(p*PI))*(1-smoothstep(.57,.98,p)))
    for mat in seal_mats:
        var tone:=mat.albedo_color
        tone.a=.42*(1.0-smoothstep(.35,.87,p))
        mat.albedo_color=tone
    if p>=.98: seal.hide()
    var lights:=flash.get_child(0) as OmniLight3D
    lights.light_energy=.75*sin(PI*p)
    for i in range(1,flash.get_child_count()):
        var mote:=flash.get_child(i) as Node3D
        var k:=clampf((total-.6-.045*(i%9))/1.75,0,1)
        var theta:=i*2.4+1.6*k
        mote.position=Vector3(cos(theta)*(.73+k*1.2),.2+k*(1.15+(i%6)*.6),sin(theta)*(.73+k*1.2))
        mote.visible=k>0 and k<1
        mote.rotation.z=theta*.45
        mote.scale=Vector3.ONE*maxf(.01,sin(k*PI))

func skip() -> void:
    if not active: return
    active=false
    set_process_input(false)
    _reset_face()
    _stop_audio()
    cue.stop()
    AudioDirector.end_cinema(self)
    layer.hide()
    if is_instance_valid(flash): flash.queue_free()
    if is_instance_valid(seal):
        seal.hide()
        seal.queue_free()
    flash=null
    seal=null
    if is_instance_valid(old_camera): old_camera.make_current()
    camera.queue_free()
    for obj in hidden:
        if is_instance_valid(obj): obj.show()
    hidden.clear()
    Input.mouse_mode=old_mouse
    g.player.visual.rotation.y=pose
    if kind=="quest" and is_instance_valid(g.npc):
        g.npc.global_transform=speaker_pose
        Models.play_preferred(Models.animation_player(g.npc),["quest_wait","idle","repos"],false)
    if posed_ending:
        g.player.global_position=hero_before
        posed_ending=false
    g.player.set_physics_process(true)
    g.player.set_process_unhandled_input(true)
    if is_instance_valid(g.mobile_controls):
        g.mobile_controls.clear_all()
        g.mobile_controls.set_process_input(true)
    g.prev_z=g.player.position.z
    var previous:=actor
    actor=null
    g._film_finished(kind,previous)

func _exit_tree() -> void:
    if active:
        _stop_audio()
        AudioDirector.end_cinema(self)


