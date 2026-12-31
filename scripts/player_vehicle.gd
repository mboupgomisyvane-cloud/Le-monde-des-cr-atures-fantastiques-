extends CharacterBody3D
## Arcade driving, separate from the four autonomous city cars.
var speed := 0.0
var wheels: Array[Node3D] = []
var car_collision: CollisionShape3D
var roll := 0.0
var steering := 0.0
var occupied := false

func configure(new_wheels: Array[Node3D], shape: CollisionShape3D) -> void:
    wheels = new_wheels
    car_collision = shape
    floor_snap_length = .4
    floor_max_angle = deg_to_rad(38)

func set_occupied(value: bool) -> void:
    occupied = value
    var marker: Label3D = get_meta("label") if has_meta("label") else null
    if is_instance_valid(marker): marker.visible = not value
    if not value:
        speed = 0.0
        velocity = Vector3.ZERO
        steering=0.0
        var steering_wheel:Node3D=get_meta("steering_visual") if has_meta("steering_visual") else null
        if is_instance_valid(steering_wheel): steering_wheel.rotation.y=0.0

func drive(input: Vector2, brake: bool, boost: bool, delta: float) -> void:
    var throttle := -input.y
    var target := throttle * (20.0 if boost else 15.0) if throttle >= 0 else throttle * 5.0
    var rate := 25.0 if brake else (8.5 if absf(throttle)>.05 else 7.0)
    speed = move_toward(speed, 0.0 if brake else target, rate * delta)
    steering = move_toward(steering,input.x,delta*5.0)
    var steering_wheel:Node3D=get_meta("steering_visual") if has_meta("steering_visual") else null
    if is_instance_valid(steering_wheel): steering_wheel.rotation.y=-steering*1.22
    if absf(speed)>.12:
        var new_yaw := rotation.y - steering * clampf(absf(speed)/3.0,.22,1.0) * (1.25 if absf(speed)<9 else .85) * signf(speed) * delta
        # Reject a turn that would rotate the collision box into a wall or car.
        var query:=PhysicsShapeQueryParameters3D.new()
        query.shape=car_collision.shape
        query.transform=Transform3D(Basis(Vector3.UP,new_yaw),global_position+Vector3.UP*(car_collision.position.y+.04))
        query.exclude=[get_rid()]
        query.collision_mask=collision_mask
        if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
            rotation.y=new_yaw
    var forward := -global_basis.z
    velocity.x = forward.x*speed
    velocity.z = forward.z*speed
    velocity.y -= 9.8*delta
    move_and_slide()
    var actual := get_real_velocity().dot(forward)
    if absf(actual)<absf(speed)-1.0: speed=actual
    roll -= actual*delta/.42
    for wheel in wheels:
        wheel.rotation=Vector3(roll,-steering*.35 if wheel.position.z<0 else 0.0,0.0)

func safe_exit_position(hero: CharacterBody3D) -> Vector3:
    var space := get_world_3d().direct_space_state
    var capsule := CapsuleShape3D.new()
    capsule.radius=.43
    capsule.height=1.80
    for offset in [Vector3(2.35,0,0),Vector3(-2.35,0,0),Vector3(0,0,3.35),Vector3(0,0,-3.35),Vector3(2.5,0,2.7),Vector3(-2.5,0,2.7)]:
        var p: Vector3=global_position+global_basis*offset
        var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2,1,[get_rid(),hero.get_rid()])
        var hit:=space.intersect_ray(ray)
        if hit.is_empty() or hit.normal.y<.75 or absf(hit.position.y-global_position.y)>1.0: continue
        var ground: Vector3=hit.position+Vector3.UP*.09
        var query:=PhysicsShapeQueryParameters3D.new()
        query.shape=capsule
        query.transform=Transform3D(Basis.IDENTITY,ground+Vector3.UP*.92)
        query.collision_mask=1
        query.exclude=[hero.get_rid()]
        if space.intersect_shape(query,1).is_empty(): return ground
    return Vector3.INF
