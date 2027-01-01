extends CharacterBody3D
## Boss supplied by the creator: original skin, texture and clips.
signal damage_player
signal conquered
const Models=preload("res://scripts/model_assets.gd")
const MAX_HP=18
const HOME=Vector3(0,.05,-45)
var hp:=MAX_HP
var unlocked:=false
var defeated:=false
var state:="locked"
var timer:=0.0
var cooldown:=1.0
var phase:=1
var attack_count:=0
var attack_range:=3.0
var clip:="attack_melee"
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
    capsule.radius=.82
    capsule.height=3.0
    collider.shape=capsule
    collider.position.y=1.5
    add_child(collider)
    model=Models.attach(self,"res://assets/ch8/CH8-Boss-Original.glb",3.2)
    assert(model!=null,"GLB original du boss requis")
    anim=Models.animation_player(model)
    assert(anim!=null and anim.has_animation("attack_energy") and anim.has_animation("defeat"))
    marker=Label3D.new()
    marker.position.y=3.7
    marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    marker.font_size=42
    marker.outline_size=10
    marker.pixel_size=.008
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
    telegraph.position.y=.045
    telegraph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(telegraph)
    telegraph.hide()
    set_unlocked(false)
    play("guard",true)
func play(name:String,loop:bool=false):
    if not is_instance_valid(anim) or not anim.has_animation(name):return
    if current_clip==name:return
    current_clip=name
    anim.get_animation(name).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
    anim.play(name,.15)
func set_unlocked(value:bool):
    unlocked=value
    if defeated:return
    marker.text=L10n.display("Boss du royaume" if value else "Boss • libère les 5 créatures")
    if state=="locked" and value:
        state="idle"
        cooldown=.8
        play("idle",true)
func restore(victory:bool):
    if victory:
        defeated=true
        hp=0
        state="defeated"
        telegraph.hide()
        collider.disabled=true
        marker.text=L10n.display("Boss vaincu")
        play("defeat")
    else:
        hp=MAX_HP
func reset_fight():
    if defeated:return
    hp=MAX_HP
    phase=1
    attack_count=0
    position=HOME
    velocity=Vector3.ZERO
    state="idle" if unlocked else "locked"
    cooldown=1.0
    telegraph.hide()
    play("idle" if unlocked else "guard",true)
func in_range(p:Vector3)->bool:
    return unlocked and not defeated and p.distance_to(global_position)<3.35
func receive_hit(damage:int=1)->bool:
    if defeated or not unlocked:return false
    hp=maxi(0,hp-maxi(1,damage))
    if hp<=0:
        defeated=true
        state="defeated"
        velocity=Vector3.ZERO
        telegraph.hide()
        collider.set_deferred("disabled",true)
        marker.text=L10n.display("Boss vaincu")
        play("defeat")
        conquered.emit()
    else:
        phase=2 if hp<=MAX_HP/2 else 1
        # A committed strike cannot be cancelled by button mashing.
        if state not in ["windup","strike"]:
            state="hurt"
            timer=.30
            play("hit")
    return true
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
            timer=.30
            telegraph.hide()
            if distance<=attack_range and absf(target.position.y-position.y)<1.9:
                damage_player.emit()
            if state!="strike":return
    elif state=="strike" or state=="hurt":
        timer-=delta
        if timer<=0:
            state="idle"
            cooldown=maxf(cooldown,1.10 if phase==2 else 1.65)
            play("idle",true)
    elif position.distance_to(HOME)>10.0 or target.position.distance_to(HOME)>13.0:
        var back:=HOME-position
        back.y=0
        if back.length()>.5:
            dir=back.normalized()
            play("walk",true)
        else:play("idle",true)
    else:
        if distance>.05:rotation.y=lerp_angle(rotation.y,atan2(d.x,d.z),minf(1,delta*8))
        if distance<4.2 and cooldown<=0:
            attack_count+=1
            var energy:=attack_count%3==0 or (phase==2 and attack_count%2==0)
            clip="attack_energy" if energy else ("combo" if phase==2 else "attack_melee")
            attack_range=4.5 if energy else 3.0
            timer=.80 if phase==2 else 1.05
            state="windup"
            telegraph.scale=Vector3(attack_range,1,attack_range)
            telegraph.show()
            play(clip)
        elif distance>2.25:
            dir=d.normalized()
            play("run" if phase==2 else "walk",true)
        else:play("guard",true)
    if dir.length_squared()>.01:
        rotation.y=lerp_angle(rotation.y,atan2(dir.x,dir.z),minf(1,delta*8))
    velocity.x=dir.x*(3.25 if phase==2 else 2.45)
    velocity.z=dir.z*(3.25 if phase==2 else 2.45)
    velocity.y=0 if is_on_floor() else velocity.y-9.8*delta
    move_and_slide()

