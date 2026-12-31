extends CharacterBody3D
## Exclusive chapter 3 mount. Reuses the established safe dismount contract.
const Models=preload("res://scripts/model_assets.gd")
const PATH="res://assets/glb/cheval pour se déplacer dans le chapitre3 il est animé.glb"
var speed:=0.0
var occupied:=false
var anim: AnimationPlayer
var model: Node3D
var home:=Vector3.ZERO
var saddle_height:=1.52
var saddle_offset:=0.0
var horse_collision: CollisionShape3D
const JUMP_IMPULSE:=7.2
const JUMP_GRAVITY:=13.0
var jump_buffer:=0.0
var coyote:=0.0
var jumping:=false
var jump_time:=0.0
var jump_clip:=""
var land_time:=0.0
func configure() -> void:
    set_meta("horse_mount",true)
    floor_snap_length=.45
    floor_max_angle=deg_to_rad(38)
    model=Models.attach(self,PATH,2.25,1.3,3.8)
    assert(model!=null,"Missing original chapter 3 horse")
    if model==null: return
    # The original rig has its head towards +Z, the controller advances towards -Z.
    model.rotation.y=PI
    set_meta("source_glb",PATH)
    anim=Models.animation_player(model)
    assert(anim!=null,"Original horse must be animated")
    if anim!=null:
        for clip in anim.get_animation_list():
            if String(clip).to_lower().contains("jump") or String(clip).to_lower().contains("saut"):
                jump_clip=clip
                break
    var bounds:=Models.mesh_bounds(model)
    saddle_height=bounds.size.y*.70
    var skeletons:=model.find_children("*","Skeleton3D",true,false)
    if not skeletons.is_empty():
        var rig:=skeletons[0] as Skeleton3D
        var spine:=rig.find_bone("Spine")
        if spine>=0:
            var seat:=to_local(rig.to_global(rig.get_bone_global_pose(spine).origin))
            saddle_height=clampf(seat.y+bounds.size.y*.12,bounds.size.y*.60,bounds.size.y*.90)
            saddle_offset=clampf(seat.z,-bounds.size.z*.25,bounds.size.z*.25)
    var collision:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=Vector3(clampf(bounds.size.x,.65,1.3),maxf(1.35,bounds.size.y),clampf(bounds.size.z,1.75,3.8))
    collision.shape=box
    collision.position.y=box.size.y*.5+.05
    add_child(collision)
    horse_collision=collision
    for hand in ["L","R"]:
        var grip:=Marker3D.new()
        grip.name="Rein_"+hand
        grip.position=Vector3(-.21 if hand=="L" else .21,saddle_height+.28,saddle_offset-.32)
        add_child(grip)
        set_meta("hand_target_"+hand,grip)
    _animate_mount(false)
func set_occupied(value: bool) -> void:
    occupied=value
    var marker: Label3D=get_meta("label") if has_meta("label") else null
    if is_instance_valid(marker): marker.visible=not value
    if not value:
        speed=0.0
        velocity=Vector3.ZERO
        jumping=false
        jump_buffer=0.0
        coyote=0.0
        _animate_mount(false)
func request_jump()->void:
    jump_buffer=.16

func drive(input: Vector2,brake: bool,boost: bool,delta: float) -> void:
    if is_on_floor():
        coyote=.10
        if jumping:
            jumping=false
            land_time=.14
    else:coyote=maxf(0,coyote-delta)
    jump_buffer=maxf(0,jump_buffer-delta)
    land_time=maxf(0,land_time-delta)
    if jump_buffer>0.0 and coyote>0.0 and not jumping and not brake:
        velocity.y=JUMP_IMPULSE
        jumping=true
        jump_time=0.0
        jump_buffer=0.0
        coyote=0.0
        if not jump_clip.is_empty() and anim:
            anim.get_animation(jump_clip).loop_mode=Animation.LOOP_NONE
            anim.play(jump_clip,.10)
            anim.speed_scale=anim.get_animation(jump_clip).length/(2.0*JUMP_IMPULSE/JUMP_GRAVITY)
    var throttle: float=-input.y
    var target:=throttle*(13.0 if boost else 7.5) if throttle>=0 else throttle*2.7
    speed=move_toward(speed,0.0 if brake else target,delta*(18.0 if brake else 7.0))
    if absf(input.x)>.04 and not brake:
        # Capsule-like movement: reject turns which intersect terrain or scenery.
        var next:=rotation.y-input.x*delta*(1.9 if absf(speed)<5.0 else 1.25)
        var col:=horse_collision
        if is_instance_valid(col):
            var q:=PhysicsShapeQueryParameters3D.new()
            q.shape=col.shape
            q.transform=Transform3D(Basis(Vector3.UP,next),global_position+Vector3.UP*(col.position.y+.04))
            q.exclude=[get_rid()]
            q.collision_mask=collision_mask
            if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(): rotation.y=next
    var forward: Vector3=-global_basis.z
    velocity.x=forward.x*speed
    velocity.z=forward.z*speed
    velocity.y-=JUMP_GRAVITY*delta
    # Collisions remain active: the horse must physically clear the obstacle.
    # Preserve momentum through the leap and never allow air-jumps.
    if jumping:
        jump_time+=delta
        floor_snap_length=0.0
    else:floor_snap_length=.45
    move_and_slide()
    var actual:=get_real_velocity().dot(forward)
    if absf(actual)<absf(speed)-1.0: speed=actual
    _animate_mount(boost)
func _animate_mount(boost: bool) -> void:
    if anim==null:return
    if jumping:
        # Tilt the entire visual rig into the takeoff/landing, independent of collision.
        model.rotation.x=clampf(-velocity.y*.047,-.30,.30)
        if not jump_clip.is_empty():return
        Models.play_preferred(anim,["gallop","galop","canter","run","trot"],false)
        anim.speed_scale=.75
        return
    model.rotation.x=-.055*sin(PI*land_time/.14) if land_time>0 else 0.0
    var want: Array=["idle","repos","stand","rest"]
    if absf(speed)>.25:
        if absf(speed)>7.0 or (boost and speed>5.0):
            want=["gallop","galop","canter","sprint","run","course","trot","walk","marche"]
        elif absf(speed)>3.3: want=["trot","trotter","walk","marche","run"]
        else: want=["walk","marche","trot","gallop","run"]
    Models.play_preferred(anim,want)
    if anim.current_animation!="":
        anim.get_animation(anim.current_animation).loop_mode=Animation.LOOP_LINEAR
        anim.speed_scale=clampf(absf(speed)/5.5,.75,1.6) if absf(speed)>.25 else 1.0
func safe_exit_position(hero: CharacterBody3D) -> Vector3:
    var space:=get_world_3d().direct_space_state
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.43
    capsule.height=1.8
    for offset in [Vector3(1.7,0,0),Vector3(-1.7,0,0),Vector3(0,0,2.6),Vector3(0,0,-2.6),Vector3(2.1,0,2.5),Vector3(-2.1,0,2.5)]:
        var p: Vector3=global_position+global_basis*offset
        var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2,1,[get_rid(),hero.get_rid()])
        var hit:=space.intersect_ray(ray)
        if hit.is_empty() or hit.normal.y<.75 or absf(hit.position.y-global_position.y)>1.0: continue
        var ground: Vector3=hit.position+Vector3.UP*.09
        var q:=PhysicsShapeQueryParameters3D.new()
        q.shape=capsule
        q.transform=Transform3D(Basis.IDENTITY,ground+Vector3.UP*.92)
        q.collision_mask=1
        q.exclude=[hero.get_rid()]
        if space.intersect_shape(q,1).is_empty(): return ground
    return Vector3.INF
