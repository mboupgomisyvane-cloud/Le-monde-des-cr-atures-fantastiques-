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
var saddle_frame:Node3D
var saddle_rig:Skeleton3D
var saddle_bone:=-1
var saddle_reference:=Vector3.ZERO
var saddle_model_position:=Vector3.ZERO
var rider_width:=.48
var gait_phase:=0.0
var gait:="idle"
var reins:Array[MeshInstance3D]=[]
var bit_bone:=-1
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
        saddle_rig=skeletons[0] as Skeleton3D
        # Prefer the original back bone over a static bounding-box estimate.
        for candidate in ["Spine","Spine1","Spine_01","spine","spine_01","Hips"]:
            saddle_bone=saddle_rig.find_bone(candidate)
            if saddle_bone>=0:break
        if saddle_bone>=0:
            var back:=saddle_rig.to_global(saddle_rig.get_bone_global_pose(saddle_bone).origin)
            var seat:=to_local(back)
            saddle_height=clampf(seat.y+bounds.size.y*.12,bounds.size.y*.60,bounds.size.y*.85)
            saddle_offset=clampf(seat.z,-bounds.size.z*.20,bounds.size.z*.25)
            saddle_reference=model.to_local(back)
    saddle_model_position=model.to_local(to_global(Vector3(0,saddle_height,saddle_offset)))
    rider_width=clampf(bounds.size.x*.37+.14,.37,.57)
    var collision:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=Vector3(clampf(bounds.size.x,.65,1.3),maxf(1.35,bounds.size.y),clampf(bounds.size.z,1.75,3.8))
    collision.shape=box
    collision.position.y=box.size.y*.5+.05
    add_child(collision)
    horse_collision=collision
    saddle_frame=Node3D.new()
    saddle_frame.name="SelleSuiviDos"
    add_child(saddle_frame)
    saddle_frame.position=Vector3(0,saddle_height,saddle_offset)
    for side in ["L","R"]:
        var sign_side:float=-1.0 if side=="L" else 1.0
        _rider_marker("hand_target_"+side,Vector3(sign_side*.23,.31,-.42))
        _rider_marker("foot_target_"+side,Vector3(sign_side*rider_width,-.59,-.13))
        _rider_marker("knee_target_"+side,Vector3(sign_side*(rider_width+.04),-.26,-.46))
    _make_tack()
    _animate_mount(false)

func _rider_marker(key:String,local:Vector3)->void:
    var marker:=Marker3D.new()
    marker.name=key
    saddle_frame.add_child(marker)
    marker.position=local
    set_meta(key,marker)

# Make visible points of support when the supplied mount is bareback.
# If its asset already includes named tack, keep it without duplicating.
func _make_tack()->void:
    for node in model.find_children("*","MeshInstance3D",true,false):
        var label:=String(node.name).to_lower()
        if label.contains("saddle") or label.contains("selle") or label.contains("stirrup"):
            return
    var leather:=StandardMaterial3D.new()
    leather.albedo_color=Color("#453022")
    leather.roughness=.92
    var trim:=StandardMaterial3D.new()
    trim.albedo_color=Color("#9a7a4c")
    trim.metallic=.67
    trim.roughness=.40
    var pad:=MeshInstance3D.new()
    var cushion:=SphereMesh.new()
    cushion.radius=.5
    cushion.height=1.0
    pad.mesh=cushion
    pad.material_override=leather
    saddle_frame.add_child(pad)
    pad.position=Vector3(0,-.095,.015)
    pad.scale=Vector3(rider_width*1.35,.17,.72)
    for side in ["L","R"]:
        var sign_side:float=-1.0 if side=="L" else 1.0
        var strap:=MeshInstance3D.new()
        var strip:=BoxMesh.new()
        strip.size=Vector3(.028,.48,.075)
        strap.mesh=strip
        strap.material_override=leather
        saddle_frame.add_child(strap)
        strap.position=Vector3(sign_side*rider_width,-.30,-.10)
        var loop:=MeshInstance3D.new()
        var stirrup:=TorusMesh.new()
        stirrup.inner_radius=.071
        stirrup.outer_radius=.089
        stirrup.rings=12
        stirrup.ring_segments=12
        loop.mesh=stirrup
        loop.material_override=trim
        saddle_frame.add_child(loop)
        loop.rotation.z=PI*.5
        loop.scale=Vector3(.94,1.0,1.35)
        loop.position=Vector3(sign_side*rider_width,-.57,-.13)
    if is_instance_valid(saddle_rig):
        for name in ["Head","head","Head_01","head_01","HorseHead"]:
            bit_bone=saddle_rig.find_bone(name)
            if bit_bone>=0:break
    if bit_bone>=0:
        for i in range(2):
            var rein:=MeshInstance3D.new()
            var cord:=CylinderMesh.new()
            cord.top_radius=.012
            cord.bottom_radius=.012
            cord.height=1.0
            cord.radial_segments=6
            rein.mesh=cord
            rein.material_override=leather
            add_child(rein)
            rein.hide()
            reins.append(rein)

func _update_reins()->void:
    if reins.is_empty() or not is_instance_valid(saddle_rig):return
    var head:=to_local(saddle_rig.to_global(saddle_rig.get_bone_global_pose(bit_bone).origin))
    for i in reins.size():
        var rein:=reins[i]
        rein.visible=occupied
        if not occupied:continue
        var side:String="L" if i==0 else "R"
        var hand:Node3D=get_meta("hand_target_"+side)
        var a:=to_local(hand.global_position)
        var b:=head+Vector3(-.14 if i==0 else .14,-.12,-.16)
        var gap:=b-a
        if gap.length()<.05:continue
        rein.position=(a+b)*.5
        rein.quaternion=Quaternion(Vector3.UP,gap.normalized())
        rein.scale=Vector3(1.0,gap.length(),1.0)

func rider_seat()->Vector3:
    return saddle_frame.global_position if is_instance_valid(saddle_frame) else to_global(Vector3(0,saddle_height,saddle_offset))

func rider_pitch()->float:
    return saddle_frame.rotation.x if is_instance_valid(saddle_frame) else 0.0

func _update_rider_anchors(delta:float)->void:
    if not is_instance_valid(saddle_frame) or not is_instance_valid(model):return
    var back_delta:=Vector3.ZERO
    if is_instance_valid(saddle_rig) and saddle_bone>=0:
        back_delta=model.to_local(saddle_rig.to_global(saddle_rig.get_bone_global_pose(saddle_bone).origin))-saddle_reference
        back_delta=back_delta.clamp(Vector3(-.12,-.17,-.14),Vector3(.12,.17,.14))
    var target:=to_local(model.to_global(saddle_model_position+back_delta))
    saddle_frame.position=saddle_frame.position.lerp(target,1.0-exp(-24.0*delta))
    saddle_frame.rotation.x=lerpf(saddle_frame.rotation.x,model.rotation.x*.85,1.0-exp(-20.0*delta))
    _update_reins()
    if anim!=null and anim.is_playing() and anim.current_animation_length>.001:
        gait_phase=fposmod(anim.current_animation_position/anim.current_animation_length,1.0)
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
        _update_reins()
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
    _update_rider_anchors(delta)
func _animate_mount(boost: bool) -> void:
    if anim==null:return
    if jumping:
        gait="jump"
        # Tilt the entire visual rig into the takeoff/landing, independent of collision.
        model.rotation.x=clampf(-velocity.y*.047,-.30,.30)
        if not jump_clip.is_empty():return
        Models.play_preferred(anim,["gallop","galop","canter","run","trot"],false)
        anim.speed_scale=.75
        return
    model.rotation.x=-.055*sin(PI*land_time/.14) if land_time>0 else 0.0
    gait="idle"
    var want: Array=["idle","repos","stand","rest"]
    if absf(speed)>.25:
        if absf(speed)>7.0 or (boost and speed>5.0):
            gait="gallop"
            want=["gallop","galop","canter","sprint","run","course","trot","walk","marche"]
        elif absf(speed)>3.3:
            gait="trot"
            want=["trot","trotter","walk","marche","run"]
        else:
            gait="walk"
            want=["walk","marche","trot","gallop","run"]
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
