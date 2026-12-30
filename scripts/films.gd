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
const COLORS=["#bde98b","#8ee1ff","#d2b1ff","#ffcb85","#ffe49a","#c4e7ff","#ffd68a"]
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

func setup(game) -> void:
    g=game
    enabled=OS.get_environment("CHK_SKIP_FILMS")!="1"
    if not enabled: return
    var cfg:=ConfigFile.new()
    if cfg.load(PREFS)==OK: muted=cfg.get_value("dialogue","mute",false)
    audio_player=AudioStreamPlayer.new()
    audio_player.volume_db=-1.5
    add_child(audio_player)
    cue=AudioStreamPlayer.new()
    cue.volume_db=-11.0
    add_child(cue)
    layer=CanvasLayer.new()
    layer.layer=45
    add_child(layer)
    var base:=Control.new()
    layer.add_child(base)
    base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    base.mouse_filter=Control.MOUSE_FILTER_STOP
    var accent:=Color(COLORS[g.chapter-1])
    var _top:=_rect(base,0,0,1,0,0,0,0,65,Color("#060f19f2"))
    title=_label(base,0,0,1,0,35,0,-353,64,21,accent)
    title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
    title.clip_text=true
    var _bottom:=_rect(base,0,1,1,1,0,-134,0,0,Color("#060f19f5"))
    speaker=_label(base,0,1,1,1,32,-128,-32,-93,20,accent)
    subtitle=_label(base,0,1,1,1,62,-99,-62,-10,28,Color("#fff9ee"))
    subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    var _rail:=_rect(base,0,1,1,1,0,-135,0,-132,Color("#1a3b46"))
    bar=_rect(base,0,1,0,1,0,-135,0,-132,accent)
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
    b.text=caption
    b.focus_mode=Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size",19)
    b.mouse_filter=Control.MOUSE_FILTER_STOP
    b.add_theme_stylebox_override("normal",g._hud_style(Color("#42616b"),Color("#142639")))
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
    mute_button.text="Voix coupées" if muted else "Voix activées"

func _input(e:InputEvent) -> void:
    if active and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept") or (e is InputEventKey and e.pressed and e.keycode==KEY_SPACE)):
        get_viewport().set_input_as_handled()
        skip()

func play(event:String,subject:Node3D=null) -> void:
    if active or not enabled: return
    active=true
    kind=event
    actor=subject
    idx=-1
    total=0.0
    var ch:int=g.chapter
    var name_ch:String=g.NAMES[ch-1]
    title.text="CHAPITRE %d    /    %s"%[ch,name_ch.to_upper()]
    var narration:="Narratrice"
    rows.clear()
    if kind in ["intro","rescue","outro"]:
        cue.stream=load("res://assets/cinema/"+kind+".ogg")
        cue.pitch_scale=1.0+.022*(ch-4)
        cue.play()
    match kind:
        "quest":
            var line:String=String(g.message).split(" +")[0].split(" (ancienne")[0]
            line=line.split(" : ")[-1].split(" — ")[-1]
            var label:String=["Eldrin","Fée","Fantôme mystérieux","Architecte","Guide du désert","Théon","Conducteur"][ch-1]
            rows.append(["q%d_%d"%[ch,int(g.side_done)],label,line])
        "intro":
            for k in range(3): rows.append(["i%d_%d"%[ch,k],narration,Lines.INTRO[ch-1][k]])
        "outro":
            title.text="CHAPITRE %d    /    MONDE LIBÉRÉ"%ch
            for k in [0,1 if g.side_done else 2,3]:
                rows.append(["o%d_%d"%[ch,k],narration,Lines.OUTRO[ch-1][k]])
        "rescue":
            var rank:=clampi(g.rescue_count(),1,5)
            title.text="%s    /    %d SUR 5"%[String(actor.name).to_upper(),rank]
            rows.append(["h%d"%rank,"Héros",Lines.HERO[rank-1]])
            var key:String=actor.get_meta("species")
            rows.append(["a_"+key,String(actor.name),Lines.THANKS[key]])
        "departure":
            title.text="LA GARE GIGANTESQUE    /    LE LEVIER PERDU"
            for k in range(3): rows.append(["d%d"%k,"Héros",Lines.DEPART[k]])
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
    if kind=="rescue":
        var face:Vector3=actor.global_position-g.player.global_position
        if face.length()>.02: g.player.visual.rotation.y=atan2(face.x,face.z)
        Models.play_preferred(g.player.anim,["wave","talk","salut","idle","repos"])
        _release_fx()
    else:
        Models.play_preferred(g.player.anim,["idle","repos"])
    camera=Camera3D.new()
    camera.near=.055
    add_child(camera)
    camera.make_current()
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
    var path:="res://assets/dialogues/"+current_key+".ogg"
    if ResourceLoader.exists(path):
        var stream:=load(path) as AudioStream
        if stream:
            audio_player.stream=stream
            hold=maxf(1.7,stream.get_length()+.38)
            audio_player.play()
            voiced=true
            return
    if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        voiced=true
        mute_button.text="Sous-titres"
        return
    # Some Android TTS engines return their voice list asynchronously at startup.
    var voices:=DisplayServer.tts_get_voices_for_language("fr")
    if voices.is_empty():
        if timer<1.6:
            wait_voice=timer+.18
            return
        voiced=true
        mute_button.text="Sous-titres"
        return
    var role:=2 if current_key.begins_with("a_") else (1 if speaker.text=="HÉROS" else 0)
    var pitch:float=[1.0,.90,1.14][role]
    var voice:String=voices[role%voices.size()]
    _sound_label()
    DisplayServer.tts_speak(subtitle.text,voice,97,pitch,1.0,idx+1,true)
    native_voice=true
    voiced=true

func next_line() -> void:
    if not active: return
    _stop_audio()
    idx+=1
    if idx>=rows.size():
        skip()
        return
    timer=0
    current_key=rows[idx][0]
    speaker.text=String(rows[idx][1]).to_upper()
    subtitle.text=rows[idx][2]
    hold=clampf(subtitle.text.length()/15.2+.65,2.25,8.0)
    shade.color=Color(0,0,0,1.0 if idx==0 else .44)
    if kind=="rescue" and idx==1:
        var ap:=Models.animation_player(actor.get_meta("model"))
        Models.play_preferred(ap,["rescue_joy","happy","joie","gentle_bow","look","jump","idle","repos"])
    _prepare_shot()
    _shot(0.0)

func step(dt:float) -> void:
    if not active: return
    timer+=dt
    total+=dt
    if timer>=maxf(.14,wait_voice): _speak()
    var talking:=native_voice and DisplayServer.tts_is_speaking()
    if talking: tts_started=true
    if tts_started and not talking and timer>1.3: hold=minf(hold,timer+.26)
    var v:=clampf(timer/hold,0.0,1.0)
    bar.anchor_right=(float(idx)+v)/rows.size()
    shade.color.a=1.0-smoothstep(0,.27 if idx==0 else .115,timer)
    _shot(v)
    if kind=="rescue": _sparkles()
    if timer>=hold and (not (talking or audio_player.playing) or timer>hold+6.0):
        next_line()

func _prepare_shot() -> void:
    var view:Array=VIEWS[g.chapter-1]
    if kind=="intro" and idx==0:
        origin=view[0]
        focus=view[1]
    elif kind=="outro" and idx==2:
        origin=view[2]
        focus=view[3]
    elif kind=="intro" and idx==1:
        var target:Node3D=g.creatures[0]
        if is_instance_valid(g.wolf): target=g.wolf
        var big:bool=target==g.wolf
        _portrait(target,3.8 if big else float(target.get_meta("animal_height",2.0)),1.0)
    elif kind=="rescue":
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
    var eye:=origin.lerp(focus,.115*ease)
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
        else:
            aim=station.red_train.global_position+Vector3.UP*2.0
            eye=station.red_train.global_position+Vector3(5.1,3.8,12.0)
    elif (kind=="intro" and idx==0) or (kind=="outro" and idx==2):
        camera.fov=61.0-6.0*ease
        eye.x+=ease*1.15
    elif kind=="rescue":
        eye=aim+(eye-aim).rotated(Vector3.UP,(ease-.5)*.24)
    camera.global_position=eye
    if eye.distance_to(aim)>.01: camera.look_at(aim)

func _release_fx() -> void:
    seal=actor.get_node("Sceau").duplicate() as Node3D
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
    light.light_color=Color(COLORS[g.chapter-1])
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
    _stop_audio()
    cue.stop()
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
    if posed_ending:
        g.player.global_position=hero_before
        posed_ending=false
    g.player.set_physics_process(true)
    g.player.set_process_unhandled_input(true)
    if is_instance_valid(g.mobile_controls):
        g.mobile_controls.clear_all()
        g.mobile_controls.set_process_input(true)
    g.prev_z=g.player.position.z
    g._film_finished(kind,actor)
    actor=null

func _exit_tree() -> void:
    if active: _stop_audio()
