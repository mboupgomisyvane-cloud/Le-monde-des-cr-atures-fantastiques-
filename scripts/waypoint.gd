extends Control
## Persistent, camera-relative compass. A distinct second card guides optional missions.
var bearing := 0.0
var meters := 0
var target_name := ""
var tint := Color("#73edc4")
var heading := "PRINCIPALE"
var is_secondary := false

func _ready() -> void:
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    custom_minimum_size=Vector2(224,136)

func update_target(direction: Vector3, distance: float, title: String, color: Color) -> void:
    bearing=atan2(direction.x,-direction.z)
    meters=roundi(distance)
    target_name=title
    tint=color
    visible=true
    queue_redraw()

func _center_text(value: String,y: float,requested: int,color: Color) -> void:
    value=L10n.display(value)
    var font:=L10n.font()
    var fs:=requested
    var w:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
    while w>size.x-16 and fs>11:
        fs-=1
        w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
    draw_string(font,Vector2((size.x-w)*.5,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

func _draw() -> void:
    var c:=Vector2(size.x*.5,66)
    var bg:=StyleBoxFlat.new()
    bg.bg_color=Color("#091427f4")
    bg.border_color=tint
    bg.set_border_width_all(2)
    bg.set_corner_radius_all(13)
    draw_style_box(bg,Rect2(Vector2.ZERO,size))
    _center_text(heading,21,15,tint)
    draw_circle(c,35,Color("#162e4b"))
    draw_arc(c,34,0,TAU,48,tint.darkened(.22),2,true)
    var pts:=PackedVector2Array([Vector2(0,-29),Vector2(17,16),Vector2(0,8),Vector2(-17,16)])
    for i in range(pts.size()):
        pts[i]=c+pts[i].rotated(bearing)
    draw_colored_polygon(pts,tint)
    var border:=pts.duplicate()
    border.append(pts[0])
    draw_polyline(border,Color.WHITE,1.7,true)
    _center_text(target_name,115,17,Color.WHITE)
    _center_text("À proximité" if meters<=3 else str(meters)+" m",132,14,tint)

