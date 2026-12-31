extends CharacterBody3D
class_name CH8Creature
signal interacted(id: String)
var profile: Dictionary
var target: Node3D
var danger: Node3D
var model: Node3D
var player_anim: AnimationPlayer
var origin: Vector3
var goal: Vector3
var timer: float = 0.0
var state_name: String = ""
var rng := RandomNumberGenerator.new()
var active: bool = true
var using_navigation: bool = false
var nav: NavigationAgent3D
var interact_seconds: float = 0.0

func configure(p: Dictionary, visual: Node3D, ground_offset: float = 0.5) -> void:
	profile = p
	model = visual
	if model.get_parent() != self: add_child(model)
	model.position.y = ground_offset
	var players = model.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		player_anim = players[0]
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 0.9
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.45
	add_child(collision)
	nav = NavigationAgent3D.new()
	nav.path_desired_distance = 0.35
	nav.target_desired_distance = 0.4
	add_child(nav)
	rng.seed = hash(String(profile.id))
	origin = position
	goal = position
	choose_goal()
	play_state("rest")

func choose_goal() -> void:
	var radius: float = float(profile.get("range", 0))
	var angle := rng.randf_range(0,TAU)
	var distance := rng.randf_range(radius*0.35,radius)
	goal = origin + Vector3(cos(angle)*distance,0,sin(angle)*distance)
	timer = rng.randf_range(3.0,6.0)
	if is_instance_valid(nav):
		if using_navigation: nav.target_position = goal

func play_state(s: String) -> void:
	if state_name == s: return
	state_name = s
	if not is_instance_valid(player_anim): return
	var clip := StringName(profile.get(s,profile.get("rest","idle")))
	if not player_anim.has_animation(clip): return
	var an := player_anim.get_animation(clip)
	if ["rest","move","flee"].has(s):
		an.loop_mode = Animation.LOOP_LINEAR
	else:
		an.loop_mode = Animation.LOOP_NONE
	player_anim.play(clip,0.18)

func interact() -> bool:
	if not active: return false
	if not is_instance_valid(target) or global_position.distance_to(target.global_position) > 2.5:
		return false
	interact_seconds = 2.2
	interacted.emit(String(profile.id))
	return true

func _physics_process(delta: float) -> void:
	if not active or profile.is_empty(): return
	timer -= delta
	interact_seconds -= delta
	var speed: float = float(profile.get("speed",0))
	var direction := Vector3.ZERO
	var near := is_instance_valid(target) and global_position.distance_to(target.global_position)<3.0
	# Selector: interaction > danger > curiosity > patrol > rest.
	if interact_seconds > 0.0:
		play_state("interact")
	elif is_instance_valid(danger) and global_position.distance_to(danger.global_position) < float(profile.get("retreat",0)) and speed > 0:
		direction = global_position-danger.global_position
		var candidate = global_position + direction.normalized() * 1.0
		if candidate.distance_to(origin) > float(profile.range)*1.3:
			direction = origin-global_position
		play_state("flee")
	elif near:
		play_state("alert")
		if is_instance_valid(target): turn_towards(target.global_position-global_position,delta)
	elif speed <= 0:
		play_state("rest")
	else:
		if timer <= 0:
			choose_goal()
		var waypoint := goal
		if using_navigation and nav.is_navigation_finished() == false:
			waypoint = nav.get_next_path_position()
		direction = waypoint-global_position
		direction.y = 0
		if direction.length() < 0.35:
			direction = Vector3.ZERO
			play_state("rest")
		else:
			play_state("move")
	direction.y = 0
	direction = direction.normalized()
	if direction.length_squared() > 0.01:
		turn_towards(direction,delta)
	velocity.x = move_toward(velocity.x,direction.x*speed,delta*5.0)
	velocity.z = move_toward(velocity.z,direction.z*speed,delta*5.0)
	if profile.medium == "ground":
		velocity.y = 0.0 if is_on_floor() else velocity.y-9.8*delta
	else:
		var altitude := origin.y
		var bob := sin(Time.get_ticks_msec()*0.002)*0.07
		velocity.y = clampf((altitude+bob-global_position.y)*3.0,-0.5,0.5)
	move_and_slide()

func turn_towards(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x,direction.z).length() > 0.02:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x,direction.z),clampf(delta*5.0,0.0,1.0))
