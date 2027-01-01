extends CharacterBody3D
## Une forme à la fois en mémoire. La victoire déclenche un point de reprise.
signal damage_player
signal conquered
const Models=preload("res://scripts/model_assets.gd")
const HOME=Vector3(0,.05,-49)
const ENCOUNTERS=[
    ["dragon_cristal_boss","Dragon de cristal",24,4.0],
    ["boss_final_forme1","Le Tisseur masqué",28,3.2],
    ["boss_final_forme2","Le Tisseur dévoilé",36,2.95]
]
var stage:=0
var max_hp:=24
var hp:=24
var unlocked:=false
var defeated:=false
var state:="locked"
var timer:=0.0
var cooldown:=1.0
var attack_count:=0
var attack_range:=3.0
var landing:=Vector3.ZERO
var ranged:=false
var model:Node3D
var anim:AnimationPlayer
var telegraph:MeshInstance3D
var marker:Label3D
var collider:CollisionShape3D
var current_clip:=""

func _ready():
    position=HOME
    collider=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.88 if stage==0 else .7
    capsule.height=2.8
    collider.shape=capsule
    collider.position.y=1.4
    add_child(collider)
    var config:Array=ENCOUNTERS[stage]
    max_hp=int(config[2])
    hp=max_hp
    set_meta("title",config[1])
    model=Models.attach(self,"res://assets/ch10/"+str(config[0])+".glb",float(config[3]))
    assert(model!=null,"GLB du boss requis")
    anim=Models.animation_player(model)
    assert(anim!=null and anim.has_animation("attack_melee"))
    marker=Label3D.new()
    marker.position.y=float(config[3])+.5
    marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    marker.font_size=42
    marker.outline_size=10
    marker.pixel_size=.008
    marker.visibility_range_end=26
    add_child(marker)
    telegraph=MeshInstance3D.new()
    var disk:=CylinderMesh.new()
    disk.top_radius=1.0
    disk.bottom_radius=1.0
    disk.height=.025
    telegraph.mesh=disk
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(1.0,.13,.09,.38)
    m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    m.emission_enabled=true
    m.emission=Color("#ff4755")
    telegraph.material_override=m
    telegraph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(telegraph)
    telegraph.top_level=true
    telegraph.hide()
    set_unlocked(false)
    play("hover" if stage==0 else "guard",true)

func play(clip:String,loop:bool=false):
    if not is_instance_valid(anim) or not anim.has_animation(clip):return
    if current_clip==clip and anim.is_playing():return
    current_clip=clip
    anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
    anim.play(clip,.15)

func set_unlocked(value:bool):
    unlocked=value
    if defeated:return
    marker.text=L10n.display(str(get_meta("title")) if value else "Dragon • libère les 5 créatures")
    if state=="locked" and value:
        state="idle"
        cooldown=1.3
        play("hover" if stage==0 else "idle",true)

func pacify():
    hp=0
    defeated=true
    state="defeated"
    telegraph.hide()
    collider.set_deferred("disabled",true)
    marker.hide()
    play("idle",true)

func reset_fight():
    if defeated:return
    hp=max_hp
    attack_count=0
    position=HOME
    velocity=Vector3.ZERO
    state="idle" if unlocked else "locked"
    cooldown=1.3
    telegraph.hide()
    play("hover" if stage==0 else "idle",true)

func in_range(p:Vector3)->bool:
    return unlocked and not defeated and p.distance_to(global_position)<3.65

func receive_hit(damage:int=1)->bool:
    if defeated or not unlocked:return false
    hp=maxi(0,hp-maxi(1,damage))
    if hp<=0:
        pacify()
        velocity=Vector3.ZERO
        if stage==2:
            play("bow")
            anim.queue("idle")
        else:play("touchdown" if stage==0 else "defeat")
        conquered.emit()
    elif state!="windup" and state!="strike":
        state="hurt"
        timer=.22
        play("hit")
    return true

func _prepare(target:Node3D,distance:float):
    attack_count+=1
    ranged=distance>4.0 or (stage>0 and attack_count%3==0)
    var sweep:bool=not ranged and attack_count%2==0
    var clip:="attack_melee"
    if stage==0:clip="air_strike" if ranged else ("tail_sweep" if sweep else "bite")
    else:clip="attack_energy" if ranged else ("combo" if sweep else "attack_melee")
    attack_range=2.65 if ranged else (4.65 if sweep else 3.5)
    landing=target.position if ranged else position
    landing.y=.055
    timer=1.19-.13*stage
    state="windup"
    telegraph.global_position=landing
    telegraph.scale=Vector3(attack_range,1,attack_range)
    telegraph.show()
    play(clip)

func tick(delta:float,target:CharacterBody3D):
    if defeated or not unlocked:return
    var d:=target.position-position
    d.y=0
    var distance:=d.length()
    var dir:=Vector3.ZERO
    cooldown=maxf(0,cooldown-delta)
    if state=="windup":
        timer-=delta
        if timer<=0:
            state="strike"
            timer=.34
            telegraph.hide()
            var hit:=target.position-landing
            hit.y=0
            if hit.length()<=attack_range and target.position.y<1.10:damage_player.emit()
            if state!="strike":return
    elif state=="strike" or state=="hurt":
        timer-=delta
        if timer<=0:
            if state=="strike":cooldown=1.45-.18*stage
            state="idle"
            play("hover" if stage==0 else "idle",true)
    elif position.distance_to(HOME)>10.0 or target.position.distance_to(HOME)>13.0:
        var back:=HOME-position
        back.y=0
        if back.length()>.5:
            dir=back.normalized()
            play("fly" if stage==0 else "walk",true)
        else:play("hover" if stage==0 else "idle",true)
    else:
        if distance>.05:rotation.y=lerp_angle(rotation.y,atan2(d.x,d.z),minf(1,delta*8))
        if distance<9.0 and cooldown<=0:_prepare(target,distance)
        elif distance>2.25:
            dir=d.normalized()
            play("fly" if stage==0 else ("run" if stage==2 else "walk"),true)
        else:play("hover" if stage==0 else "guard",true)
    if dir.length_squared()>.01:
        rotation.y=lerp_angle(rotation.y,atan2(dir.x,dir.z),minf(1,delta*8))
    velocity.x=dir.x*(2.5+.45*stage)
    velocity.z=dir.z*(2.5+.45*stage)
    velocity.y=0 if is_on_floor() else velocity.y-9.8*delta
    move_and_slide()

