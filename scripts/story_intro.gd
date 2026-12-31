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
const WORLD_NAMES = ["La forêt des murmures","La rivière éternelle","Les quatre lieux hantés","La cité magique","Le désert mystique","Le domaine des dieux","La gare gigantesque","Le Royaume des Bonbons","Monde IX — à découvrir","Monde X — à découvrir"]
const PALETTES = [
	[Color("#253c3c"),Color("#3a7650"),Color("#9adbbb")],
	[Color("#16384e"),Color("#2b8a9e"),Color("#aad9dd")],
	[Color("#211d36"),Color("#514465"),Color("#b09cce")],
	[Color("#283b64"),Color("#7fa8de"),Color("#e8c67f")],
	[Color("#76402a"),Color("#cf9660"),Color("#ffe6a5")],
	[Color("#42467c"),Color("#b0a8e7"),Color("#f4d781")],
	[Color("#20374c"),Color("#527a88"),Color("#e7ad72")],
	[Color("#7f3c68"),Color("#e87aa5"),Color("#ffe6b1")],
	[Color("#19182e"),Color("#695a99"),Color("#9d89d1")],
	[Color("#161d39"),Color("#3e7d99"),Color("#a8ddee")]
]
var clock: float = 0.0
var line_index: int = -1
var shot: int = -1
var stage: Node3D
var cam: Camera3D
var env: WorldEnvironment
var portal: Node3D
var group: Node3D
var particles: Array[Node3D] = []
var sub: Label
var heading: Label
var shade: ColorRect
var cue: Label
var skip: Button
var finished: bool = false
var rng := RandomNumberGenerator.new()
var audio_player: AudioStreamPlayer
var tts_id: String = ""

func _ready() -> void:
	rng.seed=82026
	env=WorldEnvironment.new()
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("#101e35")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("#dce8f7")
	environment.ambient_light_energy=0.85
	environment.fog_enabled=true
	environment.fog_density=0.019
	environment.fog_light_color=Color("#819bb3")
	env.environment=environment
	add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-30,0)
	sun.light_energy=1.5
	sun.light_color=Color("#ffe0b9")
	sun.shadow_enabled=true
	add_child(sun)
	cam=Camera3D.new()
	cam.current=true
	cam.fov=52
	add_child(cam)
	build_ui()
	audio_player=AudioStreamPlayer.new()
	add_child(audio_player)
	if narration != null:
		audio_player.stream=narration
		audio_player.play()
	elif FileAccess.file_exists("res://narration.ogg"):
		var bytes=FileAccess.get_file_as_bytes("res://narration.ogg")
		audio_player.stream=AudioStreamOggVorbis.load_from_buffer(bytes)
		audio_player.play()
	elif play_device_tts:
		var voices=DisplayServer.tts_get_voices_for_language("fr")
		if not voices.is_empty(): tts_id=voices[0]
	update_frame()

func build_ui() -> void:
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	var ctl:=Control.new()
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
	skip.text="Passer ▶"
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left=-122
	skip.offset_right=-14
	skip.offset_top=6
	skip.offset_bottom=40
	ctl.add_child(skip)
	skip.pressed.connect(finish)

func _process(delta: float) -> void:
	if finished:return
	clock += delta
	update_frame()
	if clock >= TIMES[-1]: finish()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):finish()

func update_frame() -> void:
	var ix:=0
	for k in range(LINES.size()):
		if clock >= TIMES[k]:ix=k
	if ix != line_index:
		line_index=ix
		sub.text=LINES[ix]
		if not tts_id.is_empty() and not audio_player.playing:
			DisplayServer.tts_speak(LINES[ix],tts_id,85,1.0,0.95,ix,true)
	var current:=0
	if clock>=4.5 and clock<15.0:current=1
	elif clock>=15.0 and clock<22.0:current=2
	elif clock>=22.0 and clock<30.0:current=3
	elif clock>=30.0 and clock<57.0:current=4+mini(int((clock-30.0)/2.7),9)
	elif clock>=57.0 and clock<66.0:current=14
	elif clock>=66.0:current=15
	if current!=shot:
		shot=current
		rebuild()
	var local:float
	if shot<4: local=clock-TIMES[shot]
	elif shot<14: local=fmod(clock-30.0,2.7)
	elif shot==14: local=clock-57.0
	else: local=clock-66.0
	var angle:float=0.06*local
	cam.position=Vector3(10.0*sin(angle)+2.4,4.0+0.12*sin(local),11.5-0.18*local)
	cam.look_at(Vector3(0,1.7,-3.0))
	if shot==2 and is_instance_valid(group):
		var f:=clampf(local/6.5,0.0,1.0)
		group.position=Vector3(0,0.1+sin(f*PI)*1.5,3.8-9.2*f)
		group.scale=Vector3.ONE*lerpf(1.0,0.2,pow(f,2.8))
		group.rotation.z=sin(f*TAU)*0.12
	if is_instance_valid(portal):
		portal.rotate_z(0.0025)
		var pulse:=1.0+sin(clock*2.7)*0.045
		portal.scale=Vector3.ONE*pulse
	for i in range(particles.size()):
		var p:=particles[i]
		var phase:=clock*0.55+i*0.41
		p.position=Vector3(cos(phase)*5.5,1.1+fposmod(i*0.43+clock*0.26,4.0),sin(phase)*4.0-4.0)
	var fade:=clampf(1.0-local/0.55,0.0,1.0)
	shade.color=Color(0.015,0.01,0.035,fade)
	if shot==15:
		heading.modulate.a=clampf(local/1.1,0.0,1.0)

func rebuild() -> void:
	if is_instance_valid(stage):stage.queue_free()
	stage=Node3D.new()
	add_child(stage)
	portal=null
	group=null
	particles.clear()
	heading.text=""
	heading.modulate.a=1
	var world_id:=0
	if shot>=4 and shot<14:world_id=shot-4
	elif shot==1:world_id=5
	elif shot==3:world_id=1
	elif shot==14 or shot==15:world_id=9
	var pal:Array=PALETTES[world_id]
	env.environment.background_color=pal[0].darkened(0.23)
	env.environment.fog_light_color=pal[0]
	var ground:=BoxMesh.new();ground.size=Vector3(60,0.3,65)
	add_mesh(stage,ground,Vector3(0,-0.2,-11),pal[0])
	if shot==4 or world_id==0: forest(pal)
	elif world_id==1: river(pal)
	elif world_id==2: towers(pal,true)
	elif world_id==3: towers(pal,false)
	elif world_id==4: desert(pal)
	elif world_id==5: temples(pal)
	elif world_id==6: railway(pal)
	elif world_id==7: candy(pal)
	else: unknown_world(pal)
	if shot==1 or shot==2 or shot==3 or shot==14 or shot==15 or world_id>=8:
		make_portal(pal[2])
	if shot==2 or shot==3:
		make_group()
	if shot>=4 and shot<14:
		cue.text="%02d / 10" % (world_id+1)
		heading.text=WORLD_NAMES[world_id]
		heading.add_theme_font_size_override("font_size",42)
	elif shot==15:
		cue.text=""
		heading.text="LE MONDE DES\nCRÉATURES FANTASTIQUES"
		heading.add_theme_font_size_override("font_size",62)
	else:
		cue.text=""
	for i in range(32):
		var mesh:=SphereMesh.new();mesh.radius=0.025+float(i%3)*0.012;mesh.height=mesh.radius*2.0
		particles.append(add_mesh(stage,mesh,Vector3.ZERO,pal[2],true))

func add_mesh(parent:Node3D,mesh:Mesh,at:Vector3,color:Color,glow:bool=false) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=0.55
	if glow:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled=true
		mat.emission=color
	node.material_override=mat
	parent.add_child(node)
	node.position=at
	return node

func box(parent:Node3D,at:Vector3,size:Vector3,color:Color,glow:bool=false) -> MeshInstance3D:
	var m:=BoxMesh.new();m.size=size
	return add_mesh(parent,m,at,color,glow)

func ball(parent:Node3D,at:Vector3,r:float,color:Color,glow:bool=false) -> MeshInstance3D:
	var m:=SphereMesh.new();m.radius=r;m.height=r*2
	return add_mesh(parent,m,at,color,glow)

func cylinder(parent:Node3D,at:Vector3,r:float,h:float,color:Color,top:float=-1.0) -> MeshInstance3D:
	var m:=CylinderMesh.new();m.bottom_radius=r;m.top_radius=r if top<0 else top;m.height=h;m.radial_segments=12
	return add_mesh(parent,m,at,color)

func forest(pal:Array) -> void:
	for i in range(26):
		var x:float=rng.randf_range(-18,18)
		if absf(x)<3.0:x+=5.0
		var z:=rng.randf_range(-24,-3)
		var h:=rng.randf_range(3.0,6.7)
		cylinder(stage,Vector3(x,h/2,z),0.23,h,pal[0].lightened(.15))
		for k in range(3):cylinder(stage,Vector3(x,h*0.55+k*0.77,z),1.5-k*0.3,2.4,pal[1].darkened(k*0.07),0.03)
	for i in range(12):ball(stage,Vector3(rng.randf_range(-8,8),0.17,rng.randf_range(-15,-2)),0.13,pal[2],true)

func river(pal:Array) -> void:
	box(stage,Vector3(0,0.0,-12),Vector3(6,0.12,45),pal[1])
	for i in range(14):
		var side:=1 if i%2==0 else -1
		ball(stage,Vector3(side*rng.randf_range(3.6,12),0.4,-3.0-i*1.1),rng.randf_range(.45,1.0),pal[0].lightened(.2))
	for i in range(12):
		box(stage,Vector3(-3.25+float(i)*.59,.48,-4),Vector3(.56,.18,2.2),pal[2].darkened(.35))
	for i in range(8):
		box(stage,Vector3(0,0.08,-7.0-i*2.1),Vector3(3.6,.02,.055),pal[2])

func towers(pal:Array,haunted:bool) -> void:
	for i in range(13):
		var x:=float(i%7-3)*3.1
		var z:=-8.0-float(i/7)*5.0
		if absf(x)<2.0:x+=2.5
		var h:=rng.randf_range(2.5,8.0)
		box(stage,Vector3(x,h/2,z),Vector3(1.8,h,2.0),pal[1].darkened(.13 if haunted else .0))
		cylinder(stage,Vector3(x,h+0.8,z),1.35,1.6,pal[0].lightened(.25),0.0)
		for y in range(1,int(h)):
			box(stage,Vector3(x,float(y),z+1.02),Vector3(.28,.5,.035),pal[2],true)
	if haunted:
		for i in range(9):box(stage,Vector3(float(i-4)*1.3,0.48,-4),Vector3(.5,.96,.20),pal[1])

func desert(pal:Array) -> void:
	for i in range(13):
		var m:=SphereMesh.new();m.radius=1.0;m.height=2.0
		var n:=add_mesh(stage,m,Vector3(rng.randf_range(-18,18),0,-5-rng.randf_range(0,22)),pal[1]);n.scale=Vector3(3,1.1,3)
	for i in range(3):
		cylinder(stage,Vector3(float(i-1)*7,2.7,-17),4.6,5.4,pal[2].darkened(.22),0)

func temples(pal:Array) -> void:
	for i in range(8):
		var x:=float(i%4-2)*3.0
		var z:=-7.0-float(i/4)*4
		cylinder(stage,Vector3(x,2.8,z),0.42,5.6,pal[2])
		box(stage,Vector3(x,5.6,z),Vector3(.95,.28,.95),pal[1])
	box(stage,Vector3(-1.5,5.95,-9),Vector3(11,.38,6),pal[2])
	for i in range(7):ball(stage,Vector3(rng.randf_range(-15,15),rng.randf_range(6,10),rng.randf_range(-23,-10)),1.6,pal[1].lightened(.3))

func railway(pal:Array) -> void:
	for i in range(20):
		box(stage,Vector3(0,.14,-float(i)*1.3),Vector3(3.6,.18,.22),pal[1])
	for x in [-1.25,1.25]:box(stage,Vector3(x,.26,-11),Vector3(.12,.12,29),pal[2])
	for i in range(5):
		box(stage,Vector3(-4,1.4,-6-float(i)*3.4),Vector3(2.7,2.7,3.15),pal[1])
		box(stage,Vector3(-2.61,1.9,-6-float(i)*3.4),Vector3(.04,.64,2),pal[2],true)
		box(stage,Vector3(5,2.1,-6-float(i)*3.6),Vector3(.25,4.2,.25),pal[2])
	box(stage,Vector3(1,4.4,-12),Vector3(13,.25,17),pal[0])

func candy(pal:Array) -> void:
	for i in range(12):
		var x:=rng.randf_range(-15,15)
		if absf(x)<3:x+=4.5
		var z:=rng.randf_range(-22,-3)
		cylinder(stage,Vector3(x,1.2,z),0.10,2.4,Color("#fff1da"))
		var m:=CylinderMesh.new();m.top_radius=.67;m.bottom_radius=.67;m.height=.20
		var n:=add_mesh(stage,m,Vector3(x,2.65,z),Color.from_hsv(float(i)/12.0,.62,.96))
		n.rotation_degrees.x=90
	for i in range(4):
		var x:=float(i-2)*3.3
		box(stage,Vector3(x,1.0,-12),Vector3(2.5,2.0,2.4),Color("#a65d43"))
		cylinder(stage,Vector3(x,2.8,-12),1.65,1.6,pal[2],0.0)
	box(stage,Vector3(0,.04,-6),Vector3(13,.12,1.5),Color("#613524"))

func unknown_world(pal:Array) -> void:
	for i in range(16):
		var x:=rng.randf_range(-16,16)
		if absf(x)<3: x+=4
		var c:=cylinder(stage,Vector3(x,1.0,-4-rng.randf_range(0,20)),rng.randf_range(.4,1.2),rng.randf_range(2.0,5.5),pal[1].darkened(.4),0.0)
		c.rotation.z=rng.randf_range(-.18,.18)

func make_portal(color:Color) -> void:
	portal=Node3D.new();stage.add_child(portal);portal.position=Vector3(0,2.8,-5.7)
	var ring:=TorusMesh.new();ring.inner_radius=2.1;ring.outer_radius=2.34;ring.rings=48;ring.ring_segments=16
	var n:=add_mesh(portal,ring,Vector3.ZERO,color,true);n.rotation.x=PI/2
	var disc:=CylinderMesh.new();disc.top_radius=2.08;disc.bottom_radius=2.08;disc.height=.04;disc.radial_segments=64
	var surface:=add_mesh(portal,disc,Vector3.ZERO,Color("#443c91"),true);surface.rotation.x=PI/2
	var mat:=ShaderMaterial.new()
	var sh:=Shader.new()
	sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
void fragment(){
 vec2 uv=UV*2.0-1.0;float r=length(uv);float a=atan(uv.y,uv.x);
 float wave=sin(a*5.0-r*19.0+TIME*2.6)+sin(r*24.0-TIME*3.0);
 vec3 c=mix(vec3(.08,.14,.38),vec3(.50,.82,1.),smoothstep(-.8,1.5,wave));
 ALBEDO=c;EMISSION=c*.7;
}"""
	mat.shader=sh
	surface.material_override=mat
	for i in range(20):
		var a:=TAU*float(i)/20
		ball(portal,Vector3(cos(a)*2.46,sin(a)*2.46,0),.075,color,true)

func make_group() -> void:
	group=Node3D.new();stage.add_child(group);group.position=Vector3(0,.1,3.8)
	var hero:=Models.attach(group,Models.PLAYER,1.8)
	if hero!=null:
		Models.play_preferred(Models.animation_player(hero),["look_around","idle_breath"] if shot==3 else ["walk","idle_breath"])
	var pets=[Models.CAT, "res://assets/rescue/renard.glb"]
	for i in range(2):
		var companion:=Node3D.new()
		group.add_child(companion)
		companion.position.x=-1.2 if i==0 else 1.2
		if ResourceLoader.exists(pets[i]):
			Models.attach(companion,pets[i],.8)

func finish() -> void:
	if finished:return
	finished=true
	if audio_player.playing:audio_player.stop()
	if not tts_id.is_empty():DisplayServer.tts_stop()
	intro_finished.emit()
	if not next_scene_path.is_empty():
		get_tree().change_scene_to_file(next_scene_path)
	elif next_scene!=null:
		get_tree().change_scene_to_packed(next_scene)
	else:
		heading.text="L’aventure commence maintenant…"
		sub.text=""
		skip.text="Rejouer"
		skip.pressed.disconnect(finish)
		skip.pressed.connect(func():get_tree().reload_current_scene())
