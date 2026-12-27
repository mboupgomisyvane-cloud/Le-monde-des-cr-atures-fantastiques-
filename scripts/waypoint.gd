extends Control
## Camera-relative compass, independent of world lighting.
var bearing := 0.0
var meters := 0
var target_name := ""
var tint := Color("#ffe173")

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(252, 144)

func update_target(direction: Vector3, distance: float, title: String, color: Color) -> void:
    bearing = atan2(direction.x, -direction.z)
    meters = roundi(distance)
    target_name = title
    tint = color
    visible = true
    queue_redraw()

func _draw() -> void:
    var c := Vector2(size.x * 0.5, 57)
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color("#091427e6")
    bg.border_color = tint.darkened(0.25)
    bg.set_border_width_all(2)
    bg.set_corner_radius_all(16)
    draw_style_box(bg, Rect2(Vector2(0, 0), size))
    draw_circle(c, 44, Color("#162e4b"))
    draw_arc(c, 43, 0, TAU, 60, tint.darkened(0.28), 2.5, true)
    var pts := PackedVector2Array([Vector2(0,-37), Vector2(21,19), Vector2(0,10), Vector2(-21,19)])
    for i in range(pts.size()):
        pts[i] = c + pts[i].rotated(bearing)
    draw_colored_polygon(pts, tint)
    var border := pts.duplicate()
    border.append(pts[0])
    draw_polyline(border, Color("#fff9dc"), 2.5, true)
    var font := ThemeDB.fallback_font
    var description := target_name + "  •  " + str(meters) + " m"
    var w := font.get_string_size(description, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
    draw_string(font, Vector2((size.x-w)*0.5, 126), description, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
