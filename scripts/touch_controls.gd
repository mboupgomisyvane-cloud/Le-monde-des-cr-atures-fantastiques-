extends Control
## Six visible mobile controls and an independent camera finger.
const JOYSTICK_RADIUS := 91.0
const STICK_RADIUS := 40.0
const BUTTON_RADIUS := 54.0
const DEADZONE := 0.13
const PALETTE := {"jump": Color("#ffc82c"), "sprint": Color("#f14949"), "crouch": Color("#ac65f4"), "interact": Color("#20d29a"), "attack": Color("#ec843b")}
const CAPTIONS := {"jump": "SAUTER", "sprint": "SPRINT", "crouch": "FLÉCHIR", "interact": "ATTRAPER", "attack": "ATTAQUE"}
var joystick_center := Vector2.ZERO
var button_centers := {}
var joystick_finger := -1
var fingers := {}
var stick := Vector2.ZERO
var jump_pending := false
var interact_pending := false
var attack_pending := false
var camera_finger := -1
var camera_last := Vector2.ZERO
var camera_delta := Vector2.ZERO
var attack_ready := false
var interaction_caption := "ATTRAPER"
var interaction_ready := false
var peaceful := false
var driving := false
var riding := false

func set_driving(value: bool,horse: bool=false) -> void:
    if driving==value and riding==horse: return
    driving=value
    riding=horse
    clear_all()

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(_layout)
    _layout()

func _layout() -> void:
    var area := get_viewport_rect().size
    joystick_center = Vector2(128.0, area.y - 126.0)
    button_centers = {
        "attack": Vector2(area.x - 83.0, area.y - 325.0),
        "jump": Vector2(area.x - 83.0, area.y - 202.0),
        "sprint": Vector2(area.x - 83.0, area.y - 79.0),
        "crouch": Vector2(area.x - 207.0, area.y - 79.0),
        "interact": Vector2(area.x - 207.0, area.y - 202.0)
    }
    queue_redraw()

func control_count() -> int:
    return (5 if riding else 4) if driving else 1 + button_centers.size()

func movement_vector() -> Vector2:
    var magnitude := stick.length()
    if magnitude <= DEADZONE:
        return Vector2.ZERO
    return stick.normalized() * clampf((magnitude - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)

func held(action: String) -> bool:
    return fingers.values().has(action)

func consume_jump() -> bool:
    var pending := jump_pending
    jump_pending = false
    return pending

func consume_interact() -> bool:
    var pending := interact_pending
    interact_pending = false
    return pending

func consume_attack() -> bool:
    var pending:=attack_pending
    attack_pending=false
    return pending

func consume_camera_drag() -> Vector2:
    var pending:=camera_delta
    camera_delta=Vector2.ZERO
    return pending

func set_attack_ready(value: bool) -> void:
    if attack_ready!=value:
        attack_ready=value
        queue_redraw()

func set_interaction(caption: String, ready: bool) -> void:
    if caption != interaction_caption or ready != interaction_ready:
        interaction_caption = caption
        interaction_ready = ready
        queue_redraw()

func clear_all() -> void:
    joystick_finger = -1
    fingers.clear()
    stick = Vector2.ZERO
    jump_pending = false
    interact_pending = false
    attack_pending = false
    camera_finger = -1
    camera_delta = Vector2.ZERO
    queue_redraw()

func _notification(what: int) -> void:
    if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        clear_all()

func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or get_tree().paused:
        return
    var captured := false
    if event is InputEventScreenTouch:
        captured = on_touch(event.index, event.position, event.pressed, event.canceled)
    elif event is InputEventScreenDrag:
        captured = on_drag(event.index, event.position)
    if captured:
        get_viewport().set_input_as_handled()

func on_touch(index: int, point: Vector2, pressed: bool, canceled: bool = false) -> bool:
    if not pressed or canceled:
        if index == camera_finger:
            camera_finger=-1
            return true
        if index == joystick_finger:
            joystick_finger = -1
            stick = Vector2.ZERO
            queue_redraw()
            return true
        if fingers.has(index):
            fingers.erase(index)
            queue_redraw()
            return true
        return false
    if joystick_finger == -1 and point.distance_to(joystick_center) <= JOYSTICK_RADIUS + 22.0:
        joystick_finger = index
        _move_stick(point)
        return true
    for action in button_centers:
        if peaceful and action in ["attack","interact"]:continue
        if driving and (action=="attack" or (action=="crouch" and not riding)): continue
        if point.distance_to(button_centers[action]) <= BUTTON_RADIUS + 10.0:
            fingers[index] = action
            if action == "jump":
                jump_pending = true
            elif action == "interact":
                interact_pending = true
            elif action == "attack":
                attack_pending = true
            queue_redraw()
            return true
    # Keep settings/menu and the top HUD reserved; any other free space rotates the camera.
    if camera_finger<0 and point.y>=180.0 and point.y<get_viewport_rect().size.y-12:
        camera_finger=index
        camera_last=point
        return true
    return false

func on_drag(index: int, point: Vector2) -> bool:
    if index==camera_finger:
        camera_delta+=(point-camera_last)
        camera_last=point
        return true
    if index == joystick_finger:
        _move_stick(point)
        return true
    return fingers.has(index)

func _move_stick(point: Vector2) -> void:
    stick = ((point - joystick_center) / (JOYSTICK_RADIUS - STICK_RADIUS * 0.4)).limit_length(1.0)
    queue_redraw()

func _draw() -> void:
    if button_centers.is_empty():
        return
    var font := L10n.font()
    draw_circle(joystick_center, JOYSTICK_RADIUS + 4.0, Color(0.01, 0.025, 0.06, 0.45))
    draw_circle(joystick_center, JOYSTICK_RADIUS, Color(0.04, 0.095, 0.17, 0.56))
    draw_arc(joystick_center, JOYSTICK_RADIUS, 0.0, TAU, 64, Color(0.72, 0.87, 0.98, 0.80), 3.0, true)
    for angle in [0.0, PI / 2.0, PI, 3.0 * PI / 2.0]:
        var v := Vector2(cos(angle), sin(angle))
        draw_line(joystick_center + v * 66.0, joystick_center + v * 81.0, Color(0.73, 0.87, 1.0, 0.72), 3.0, true)
    var knob := joystick_center + stick * (JOYSTICK_RADIUS - STICK_RADIUS * 0.40)
    draw_circle(knob, STICK_RADIUS, Color(0.58, 0.80, 0.96, 0.90) if joystick_finger >= 0 else Color(0.36, 0.56, 0.73, 0.88))
    draw_arc(knob, STICK_RADIUS, 0.0, TAU, 48, Color(0.93, 0.97, 1.0, 0.85), 2.5, true)
    for action in button_centers:
        if peaceful and action in ["attack","interact"]:continue
        if driving and (action=="attack" or (action=="crouch" and not riding)): continue
        var center: Vector2 = button_centers[action]
        var tint: Color = PALETTE[action]
        var active := held(action)
        if action == "interact" and not interaction_ready:
            tint = tint.darkened(0.35)
        if action == "attack" and not attack_ready:
            tint = tint.darkened(.22)
        draw_circle(center + Vector2(0, 4), BUTTON_RADIUS + 4.0, Color(0.01, 0.02, 0.04, 0.45))
        draw_circle(center, BUTTON_RADIUS, tint.lightened(0.20) if active else Color(tint.r, tint.g, tint.b, 0.85))
        draw_arc(center, BUTTON_RADIUS, 0.0, TAU, 48, tint.lightened(0.45), 3.4, true)
        var icon_color := Color("#27203b") if action == "jump" else Color.WHITE
        var mid := center + Vector2(0, -13)
        if (action=="jump" and driving and not riding) or (action=="crouch" and riding):
            draw_rect(Rect2(mid-Vector2(12,13),Vector2(24,26)),icon_color,false,4)
            draw_line(mid+Vector2(-7,0),mid+Vector2(7,0),icon_color,3,true)
        elif action == "jump":
            draw_line(mid + Vector2(0, 13), mid + Vector2(0, -15), icon_color, 5, true)
            draw_line(mid + Vector2(-13, -2), mid + Vector2(0, -15), icon_color, 5, true)
            draw_line(mid + Vector2(13, -2), mid + Vector2(0, -15), icon_color, 5, true)
        elif action == "sprint":
            for dx in [-10, 7]:
                draw_line(mid + Vector2(dx - 6, -12), mid + Vector2(dx + 7, 0), icon_color, 4.5, true)
                draw_line(mid + Vector2(dx + 7, 0), mid + Vector2(dx - 6, 12), icon_color, 4.5, true)
        elif action=="attack":
            draw_line(mid+Vector2(-13,15),mid+Vector2(12,-13),icon_color,6,true)
            draw_colored_polygon(PackedVector2Array([mid+Vector2(9,-15),mid+Vector2(19,-20),mid+Vector2(14,-7)]),icon_color)
            draw_line(mid+Vector2(-14,0),mid+Vector2(0,14),icon_color,4,true)
        elif action == "interact":
            # Open palm: four fingers, thumb and hand silhouette.
            draw_polyline(PackedVector2Array([mid + Vector2(-14, 7), mid + Vector2(-19, -1), mid + Vector2(-16, -5), mid + Vector2(-7, 2), mid + Vector2(-7, -15), mid + Vector2(-2, -17), mid + Vector2(1, -3), mid + Vector2(2, -18), mid + Vector2(7, -16), mid + Vector2(8, -3), mid + Vector2(11, -13), mid + Vector2(16, -10), mid + Vector2(15, 5), mid + Vector2(9, 15), mid + Vector2(-5, 15), mid + Vector2(-14, 7)]), icon_color, 3.2, true)
        else:
            draw_circle(mid + Vector2(2, -13), 6.0, icon_color)
            draw_polyline(PackedVector2Array([mid + Vector2(2, -6), mid + Vector2(-8, 3), mid + Vector2(10, 7), mid + Vector2(4, 18)]), icon_color, 4.0, true)
        var caption: String = interaction_caption if action == "interact" else CAPTIONS[action]
        if (driving and not riding and action=="jump") or (riding and action=="crouch"): caption="FREIN"
        if driving and action=="sprint": caption="GALOP" if riding else "BOOST"
        caption=L10n.display(caption)
        var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
        draw_string(font, center + Vector2(-width * 0.5, 28), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, icon_color)


