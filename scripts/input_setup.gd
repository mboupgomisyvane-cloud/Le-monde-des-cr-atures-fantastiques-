extends Node
func _ready() -> void:
    _bind("move_left", KEY_A)
    _bind("move_left", KEY_Q)
    _bind("move_right", KEY_D)
    _bind("move_forward", KEY_W)
    _bind("move_forward", KEY_Z)
    _bind("move_back", KEY_S)
    _bind("jump", KEY_SPACE)
    _bind("interact", KEY_E)
    _bind("attack", KEY_F)
    _bind("sprint", KEY_SHIFT)
    _bind("crouch", KEY_CTRL)
    _bind("move_left", KEY_LEFT)
    _bind("move_right", KEY_RIGHT)
    _bind("move_forward", KEY_UP)
    _bind("move_back", KEY_DOWN)
func _bind(action: String, key: Key) -> void:
    if not InputMap.has_action(action): InputMap.add_action(action)
    var ev := InputEventKey.new()
    ev.physical_keycode = key
    InputMap.action_add_event(action,ev)

