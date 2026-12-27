extends CharacterBody3D

const Models = preload("res://scripts/model_assets.gd")
const SPEED := 5.2
const JUMP_VELOCITY := 4.5
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var yaw := 0.0
var pitch := -0.22
var look_finger := -1

func _ready() -> void:
    if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_camera(event.relative)
    if event is InputEventScreenTouch:
        var size := get_viewport().get_visible_rect().size
        if event.pressed and event.position.x > size.x * 0.40 and event.position.y < size.y - 135:
            look_finger = event.index
        elif not event.pressed and event.index == look_finger:
            look_finger = -1
    if event is InputEventScreenDrag and event.index == look_finger:
        _rotate_camera(event.relative * 1.8)
    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event.is_action_pressed("interact"):
        var scene := get_tree().current_scene
        if scene and scene.has_method("interact"):
            scene.interact()

func _rotate_camera(relative: Vector2) -> void:
    yaw -= relative.x * 0.003
    pitch = clampf(pitch - relative.y * 0.002, -0.8, 0.35)
    rotation.y = yaw
    var pivot := get_node_or_null("CameraPivot")
    if pivot:
        pivot.rotation.x = pitch

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = JUMP_VELOCITY
    var input_dir := Input.get_vector("move_left","move_right","move_forward","move_back")
    var direction := (transform.basis * Vector3(input_dir.x,0,input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x,0,SPEED)
        velocity.z = move_toward(velocity.z,0,SPEED)
    move_and_slide()
    var anim := Models.animation_player(get_node_or_null("ModeleGLB"))
    if anim != null:
        if not is_on_floor():
            Models.play_preferred(anim, ["jump", "saut"], false)
        elif direction.length_squared() > 0.05:
            Models.play_preferred(anim, ["run", "walk", "course", "marche"], false)
        else:
            Models.play_preferred(anim, ["idle", "repos", "stand"], false)

