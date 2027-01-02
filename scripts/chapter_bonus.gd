extends Node3D
const Checkpoint=preload("res://scripts/session_checkpoint.gd")
## The farm is a separate, optional epilogue after the ten campaign chapters.
const Archive=preload("res://scripts/cinema_archive.gd")
const Campaign=preload("res://scripts/late_campaign.gd")
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
const Player=preload("res://scripts/player.gd")
const Controls=preload("res://scripts/touch_controls.gd")
const Compass=preload("res://scripts/waypoint.gd")
const World=preload("res://scripts/bonus_world.gd")
const Words=preload("res://scripts/bonus_text.gd")
const Maze=preload("res://scripts/bonus_maze.gd")
const SAVE="user://chapter_bonus.cfg"
const ENTRY:=Vector3(0,.15,50)
const FARM:=Vector3(0,.15,-74)
var replay:Dictionary={}
var world:=World.new()
var player:CharacterBody3D
var mobile_controls:Control
var compass:Control
var state_label:Label
var status_label:Label
var stage:=0
var complete:=false
var intro_seen:=false
var saving:=0.0
var leaving:=false
var film_active:=false
var film_kind:=""
var film_time:=0.0
var film_duration:=12.0
var film_camera:Camera3D
var last_camera:Camera3D
var film_layer:CanvasLayer
var film_voice:AudioStreamPlayer
var speech_native:=false
var next_cell:=Vector2i(-1,-1)
var hint_route:Array[Vector2i]=[]

func trb(i:int)->String:return Words.get_text(L10n.language,i)

func _ready()->void:
    if not Campaign.bonus_unlocked() or not PlayAccess.can_access_chapter(11):
        get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn")
        return
    replay=Archive.request(self)
    if replay.is_empty():Campaign.from_chapter(self)
    add_child(world)
    world.build()
    _make_player()
    if replay.is_empty():
        _load()
        Checkpoint.restore(SAVE,11,player)
    elif replay.get("event","")=="outro":
        stage=1
        player.position=FARM
    _make_ui()
    AudioDirector.enter_chapter(self,11,player)
    if not replay.is_empty():
        _cinematic(String(replay.get("event","intro")))
        return
    _save()
    if not intro_seen and OS.get_environment("CHK_SKIP_FILMS")!="1":
        _cinematic("intro")
    elif not intro_seen:
        intro_seen=true
        _save()

func _make_player()->void:
    player=CharacterBody3D.new()
    player.name="Joueur"
    player.set_meta("hero_name","John")
    player.set_script(Player)
    add_child(player)
    player.position=ENTRY
    var col:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.42
    capsule.height=1.8
    col.shape=capsule
    col.position.y=.9
    player.add_child(col)
    var hero:=Models.attach(player,Models.PLAYER,1.8)
    assert(hero!=null,"Missing original John")
    Wardrobe.apply(hero,11)
    var pivot:=Node3D.new()
    pivot.position.y=1.63
    player.add_child(pivot)
    var arm:=SpringArm3D.new()
    arm.name="CameraArm"
    arm.spring_length=5.2
    var shape:=SphereShape3D.new()
    shape.radius=.18
    arm.shape=shape
    pivot.add_child(arm)
    arm.add_excluded_object(player.get_rid())
    var cam:=Camera3D.new()
    cam.fov=65
    cam.current=true
    arm.add_child(cam)
    player.configure_model(hero,null,col,pivot)

func _panel_style()->StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=Color("#071b33ee")
    s.border_color=Color("#70c9ff")
    s.set_border_width_all(2)
    s.set_corner_radius_all(13)
    s.content_margin_left=15
    s.content_margin_right=15
    s.content_margin_top=9
    s.content_margin_bottom=9
    return s

func _make_ui()->void:
    var layer:=CanvasLayer.new()
    add_child(layer)
    var hud:=Control.new()
    layer.add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var panel:=PanelContainer.new()
    panel.position=Vector2(16,14)
    panel.custom_minimum_size=Vector2(405,94)
    panel.add_theme_stylebox_override("panel",_panel_style())
    hud.add_child(panel)
    var column:=VBoxContainer.new()
    panel.add_child(column)
    var title:=Label.new()
    title.text=trb(0)
    title.add_theme_font_override("font",L10n.font())
    title.add_theme_font_size_override("font_size",22)
    column.add_child(title)
    state_label=Label.new()
    state_label.add_theme_font_override("font",L10n.font())
    state_label.add_theme_font_size_override("font_size",20)
    column.add_child(state_label)
    status_label=Label.new()
    status_label.add_theme_font_override("font",L10n.font())
    status_label.add_theme_font_size_override("font_size",16)
    column.add_child(status_label)
    compass=Compass.new()
    compass.heading=trb(11)
    hud.add_child(compass)
    compass.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    compass.offset_left=-245
    compass.offset_right=-18
    compass.offset_top=78
    compass.offset_bottom=215
    var back:=Button.new()
    back.text=preload("res://scripts/immersion_words.gd").label(L10n.language,2)
    back.add_theme_font_override("font",L10n.font())
    back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    back.offset_left=-142
    back.offset_right=-18
    back.offset_top=14
    back.offset_bottom=64
    hud.add_child(back)
    back.pressed.connect(func():Updater.show_settings(self))
    if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        var touch:=CanvasLayer.new()
        touch.layer=5
        add_child(touch)
        mobile_controls=Controls.new()
        mobile_controls.peaceful=true
        touch.add_child(mobile_controls)
    _update_hud()

func _update_hud()->void:
    if complete:
        state_label.text=trb(3)
        status_label.text=trb(9)
        compass.hide()
        return
    state_label.text=trb(1) if stage==0 else trb(2)
    status_label.text=trb(8) if stage==1 else ""
    var dest:=FARM
    var distance:=player.position.distance_to(FARM)
    if stage==0:
        var p:=player.position
        var enter:=world.maze.center(Maze.ENTRY)+Vector3(0,0,Maze.CELL*.5)
        var exit:=world.maze.center(Maze.EXIT)-Vector3(0,0,Maze.CELL*.5+.7)
        if p.z>enter.z:
            dest=enter-Vector3(0,0,.7)
            distance=p.distance_to(enter)+(world.maze.route.size()-1)*Maze.CELL+Maze.CELL
        else:
            var cell:=world.maze.cell(p)
            if cell!=next_cell:
                hint_route=world.maze.path(cell,Maze.EXIT)
                next_cell=cell
            if hint_route.size()>1:
                dest=world.maze.center(hint_route[1])
                # Guide via the center of the current open corridor when turning.
                var mid:=world.maze.center(cell)
                if absf(dest.x-mid.x)>.1 and absf(p.z-mid.z)>.85:dest=Vector3(mid.x,0,mid.z)
                elif absf(dest.z-mid.z)>.1 and absf(p.x-mid.x)>.85:dest=Vector3(mid.x,0,mid.z)
                distance=p.distance_to(dest)+maxi(0,hint_route.size()-2)*Maze.CELL+Maze.CELL*.5
            else:
                dest=exit
                distance=p.distance_to(exit)
    var camera:=get_viewport().get_camera_3d()
    if camera!=null:
        var direction:=dest-player.position
        direction.y=0
        var local:=camera.global_transform.basis.inverse()*direction
        compass.update_target(local,distance,trb(1 if stage==0 else 2),Color("#70c9ff"))

func _process(delta:float)->void:
    if leaving or not is_instance_valid(player):return
    world.tick(delta,player.position)
    if film_active:
        film_time+=delta
        var t:=clampf(film_time/film_duration,0,1)
        if film_kind=="intro":
            film_camera.position=Vector3(12-8*t,8-3*t,56-10*t)
            film_camera.look_at(Vector3(0,1.8,34),Vector3.UP)
        else:
            film_camera.position=Vector3(11-6*t,7-3*t,-65-4*t)
            film_camera.look_at(Vector3(0,2,-80),Vector3.UP)
        if film_time>=film_duration:_end_film()
        return
    if not replay.is_empty():return
    if not complete and stage==0 and player.position.z < -Maze.H*Maze.CELL*.5-.4 and absf(player.position.x)<2.65:
        stage=1
        _save()
    if not complete and stage==1 and player.position.distance_to(FARM)<2.65:
        complete=true
        _save()
        if OS.get_environment("CHK_SKIP_FILMS")!="1":_cinematic("outro")
    _update_hud()
    if player.position.y<-6:
        player.position=FARM if stage>0 else ENTRY
        player.velocity=Vector3.ZERO
    saving+=delta
    if saving>8.:
        saving=0.
        _save()

func _cinematic(kind:String)->void:
    if film_active:return
    film_active=true
    film_kind=kind
    film_time=0.
    film_duration=12.0
    last_camera=get_viewport().get_camera_3d()
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    player.velocity=Vector3.ZERO
    if mobile_controls:
        mobile_controls.clear_all()
        mobile_controls.hide()
    film_camera=Camera3D.new()
    add_child(film_camera)
    film_camera.position=Vector3(12,8,56) if kind=="intro" else Vector3(11,7,-65)
    film_camera.look_at(Vector3(0,1.8,34) if kind=="intro" else Vector3(0,2,-80),Vector3.UP)
    film_camera.make_current()
    film_layer=CanvasLayer.new()
    film_layer.layer=45
    add_child(film_layer)
    var base:=Control.new()
    film_layer.add_child(base)
    base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var p:=PanelContainer.new()
    p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    p.offset_left=90
    p.offset_right=-90
    p.offset_top=-150
    p.offset_bottom=-26
    p.add_theme_stylebox_override("panel",_panel_style())
    base.add_child(p)
    var text:=Label.new()
    text.text=trb(6 if kind=="intro" else 7)
    text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    text.add_theme_font_override("font",L10n.font())
    text.add_theme_font_size_override("font_size",25)
    p.add_child(text)
    var skip:=Button.new()
    skip.text=trb(5)
    skip.position=Vector2(20,18)
    skip.custom_minimum_size=Vector2(140,50)
    skip.pressed.connect(_end_film)
    base.add_child(skip)
    film_voice=AudioStreamPlayer.new()
    film_voice.bus=&"Voice"
    film_voice.volume_db=-1.5
    add_child(film_voice)
    AudioDirector.begin_cinema(self,film_voice)
    var track:String="res://assets/bonus/voices/"+String(L10n.language)+"_"+kind+".ogg"
    if ResourceLoader.exists(track):
        film_voice.stream=load(track)
        film_voice.play()
        film_duration=maxf(9.0,film_voice.stream.get_length()+1.5)
    elif DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        var voices:PackedStringArray=L10n.voice_ids()
        if not voices.is_empty():
            DisplayServer.tts_speak(text.text,voices[0],AudioDirector.voice_percent(97),1.0,1.0,0,true)
            speech_native=true

func _end_film()->void:
    if not film_active:return
    film_active=false
    if is_instance_valid(film_voice):
        film_voice.stop()
        film_voice.queue_free()
    if speech_native:
        DisplayServer.tts_stop()
        speech_native=false
    AudioDirector.end_cinema(self)
    if is_instance_valid(last_camera):last_camera.make_current()
    if is_instance_valid(film_camera):film_camera.queue_free()
    if is_instance_valid(film_layer):film_layer.queue_free()
    player.set_physics_process(true)
    player.set_process_unhandled_input(true)
    if mobile_controls:mobile_controls.show()
    if not replay.is_empty():
        leaving=true
        Archive.finish(self)
        return
    if film_kind=="intro":intro_seen=true
    _save()

func _save(exact:bool=false)->Error:
    if not replay.is_empty():return OK
    var cfg:=ConfigFile.new()
    if FileAccess.file_exists(SAVE):
        var err:=cfg.load(SAVE)
        if err!=OK:return err
    cfg.set_value("chapter","stage",stage)
    cfg.set_value("chapter","completed",complete)
    cfg.set_value("chapter","intro_seen",intro_seen)
    cfg.set_value("campaign","active",true)
    cfg.set_value("john","position",player.position)
    if exact:
        Checkpoint.capture(cfg,player,11)
        return Checkpoint.atomic_save(cfg,SAVE)
    if cfg.has_section(Checkpoint.SECTION):cfg.erase_section(Checkpoint.SECTION)
    return cfg.save(SAVE)

func _load()->void:
    var cfg:=ConfigFile.new()
    if cfg.load(SAVE)!=OK:return
    stage=clampi(int(cfg.get_value("chapter","stage",0)),0,1)
    complete=stage==1 and bool(cfg.get_value("chapter","completed",false))
    intro_seen=bool(cfg.get_value("chapter","intro_seen",false))
    var p:Vector3=cfg.get_value("john","position",ENTRY)
    if p.is_finite() and absf(p.x)<39.5 and p.z>=-85. and p.z<=59. and p.y>=-.2 and p.y<4.:
        if stage==1 or p.z>-Maze.H*Maze.CELL*.5:player.position=p
        else:player.position=ENTRY

func _leave()->void:
    if film_active or leaving:return
    if _save()==OK:
        leaving=true
        get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn")

func _exit_tree()->void:
    if film_active:
        if is_instance_valid(film_voice):film_voice.stop()
        if speech_native:DisplayServer.tts_stop()
        AudioDirector.end_cinema(self)


func can_save_and_quit()->bool:
    return replay.is_empty() and not film_active and not leaving and is_instance_valid(player)

func save_and_quit()->bool:
    return can_save_and_quit() and _save(true)==OK
