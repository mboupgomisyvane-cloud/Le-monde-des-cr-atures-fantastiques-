extends RefCounted

# Terminus in brass, midnight enamel and honey-coloured glass.
# The pedestrian island and both rail corridors are physically separated.
const BRASS := Color("#d89d4c")
const LIGHT_GOLD := Color("#ffda82")
const COPPER := Color("#ad5834")
const IRON := Color("#153e43")
const STEEL := Color("#30696a")
const INK := Color("#112031")
const SLATE := Color("#384555")
const STONE := Color("#dbbe91")
const TILE := Color("#92745c")
const WOOD := Color("#783e2d")
const RED := Color("#983736")
const NIGHT := Color("#060f19")
const CREAM := Color("#fff1c8")
const WATER := Color("#55dbda")
const EMERALD := Color("#137075")
const AMBER := Color("#ffc066")
const DARK_GLASS := Color("#275065")
const FERN := Color("#386849")
const CLOCK_POS := Vector3(0,12,93)
const TRACK_X := 26.0
const REST_Z := 112.0
const RED_REST_Z := 71.0
const SCARLET := Color("#d1332f")
const RAIL_Y := -.58
# Blind ends at -137 and 191. Both locomotive nose (6.5 m) and tail (35.6 m)
# must pass fully behind the dark tunnel screen before a train wraps.
const END_Z := -177.0
const ENTRY_Z := 205.0
const RED_END_Z := 231.0
const RED_ENTRY_Z := -151.0
const BOX := 0
const ROD := 1
const BALL := 2
const DISC := 3
const PLAIN := 0
const METAL := 1
const GLOW := 2
const GLASS := 3
const ROOF := 4

var train_running := false
var special_train: Node3D
var red_train: Node3D
var red_speed := 0.0
var red_distance := 0.0
var red_signal_light: StandardMaterial3D
var red_steam: Array[MeshInstance3D] = []
var red_drive_wheels: Array[Node3D] = []
var red_piston: Node3D
var parked_trains: Array[Node3D] = []
var clock_hands: Array[Node3D] = []
var steam: Array[MeshInstance3D] = []
var drive_wheels: Array[Node3D] = []
var speed := 0.0
var distance := 0.0
var elapsed := 0.0
var clock_time := 0.0
var signal_light: StandardMaterial3D
var piston: Node3D
var home: Node3D
var _world: Node3D
var _builder: RefCounted
var _materials: Array[StandardMaterial3D] = []
var _shapes: Array[Mesh] = []
var _batches := {}
var _station_parent: Node3D

func build(builder: RefCounted) -> void:
    _builder = builder
    _world = builder.world
    home = _node(_world,"Gare · Verrières et quais")
    _resources()
    _begin(home)
    _platforms()
    _hall()
    _gallery()
    _workshops()
    _roundhouse()
    _flush()
    _clock()
    _trains()
    signal_light=_signal(Vector3(21.3,0,113.1),"EXPRESS",1.0)
    red_signal_light=_signal(Vector3(-21.3,0,67.1),"QUAI  2",-1.0)
    # Do not keep a strong reference back to the world builder.
    _builder = null

func _resources() -> void:
    var cube := BoxMesh.new()
    cube.size = Vector3.ONE
    _shapes.append(cube)
    var rod := CylinderMesh.new()
    rod.height = 1.0
    rod.top_radius = .5
    rod.bottom_radius = .5
    rod.rings = 0
    rod.radial_segments = 10
    _shapes.append(rod)
    var ball := SphereMesh.new()
    ball.height = 1.0
    ball.radius = .5
    ball.radial_segments = 10
    ball.rings = 4
    _shapes.append(ball)
    var disc := CylinderMesh.new()
    disc.height = 1.0
    disc.top_radius = .5
    disc.bottom_radius = .5
    disc.rings = 0
    disc.radial_segments = 40
    _shapes.append(disc)
    for i in range(5):
        var mat := StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo = true
        mat.vertex_color_is_srgb = true
        mat.roughness = .33 if i==METAL else .78
        mat.metallic = .44 if i==METAL else 0.0
        if i==GLOW:
            mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        if i==GLASS:
            mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            mat.albedo_color = Color(1,1,1,.20)
            mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _materials.append(mat)

func _node(parent: Node3D, title: String, p:=Vector3.ZERO) -> Node3D:
    var n := Node3D.new()
    n.name = title
    parent.add_child(n)
    n.position = p
    return n

# These batches make repeated detailing inexpensive even on the platform roof.
func _begin(parent: Node3D) -> void:
    _station_parent = parent
    _batches.clear()

func _put(shape:int, mode:int, p:Vector3, size:Vector3, color:Color, rot:=Basis.IDENTITY) -> void:
    var key := shape*10+mode
    if not _batches.has(key): _batches[key] = []
    var batch: Array = _batches[key]
    var basis := Basis(rot.x*size.x,rot.y*size.y,rot.z*size.z)
    batch.append(Transform3D(basis,p))
    batch.append(color)

func _flush() -> void:
    for key in _batches:
        var batch:Array = _batches[key]
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = true
        mm.mesh = _shapes[int(key/10)]
        mm.instance_count = int(batch.size()/2)
        for i in range(mm.instance_count):
            mm.set_instance_transform(i,batch[i*2])
            mm.set_instance_color(i,batch[i*2+1])
        var n := MultiMeshInstance3D.new()
        n.multimesh = mm
        var mat_index:int = key%10
        n.material_override = _materials[mat_index]
        if mat_index==GLOW or mat_index==GLASS or mat_index==ROOF:
            n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _station_parent.add_child(n)
    _batches.clear()

func _box(p:Vector3,size:Vector3,col:Color,mode:=PLAIN,rot:=Basis.IDENTITY) -> void:
    _put(BOX,mode,p,size,col,rot)

func _ell(p:Vector3,size:Vector3,col:Color,mode:=PLAIN) -> void:
    _put(BALL,mode,p,size,col)

func _cyl(p:Vector3,rad:float,h:float,col:Color,mode:=METAL,axis:=Vector3.UP,hi:=false) -> void:
    var basis := Basis(Quaternion(Vector3.UP,axis))
    _put(DISC if hi else ROD,mode,p,Vector3(rad*2,h,rad*2),col,basis)

func _bar(a:Vector3,d:Vector3,w:float,col:Color,mode:=METAL,depth:=0.0) -> void:
    if a.distance_squared_to(d)<.00001: return
    var alignment := Basis(Quaternion(Vector3.UP,(d-a).normalized()))
    _box((a+d)*.5,Vector3(w,a.distance_to(d)+.025,depth if depth>0.0 else w),col,mode,alignment)

func _solid(p:Vector3,size:Vector3,col:Color,mode:=PLAIN) -> void:
    _box(p,size,col,mode)
    _builder.barrier(p,size)

func _arc(c:Vector3,rx:float,ry:float,w:float,col:Color,count:=20,depth:=0.0,mode:=METAL) -> void:
    for k in range(count):
        var a := PI*k/count
        var d := PI*(k+1)/count
        _bar(c+Vector3(rx*cos(a),ry*sin(a),0),c+Vector3(rx*cos(d),ry*sin(d),0),w,col,mode,depth)

func _ring(c:Vector3,rad:float,w:float,col:Color,count:=36,u:=Vector3.RIGHT,v:=Vector3.UP,mode:=METAL) -> void:
    for k in range(count):
        var a := TAU*k/count
        var d := TAU*(k+1)/count
        _bar(c+rad*(u*cos(a)+v*sin(a)),c+rad*(u*cos(d)+v*sin(d)),w,col,mode)

func _sign(p:Vector3,caption:String,width:float,scale:float,side:=0.0) -> void:
    var frame := Basis(Vector3.UP,side)
    _box(p,Vector3(width,1.08,.24),BRASS,METAL,frame)
    _box(p+frame.z*.13,Vector3(width-.16,.92,.07),INK,PLAIN,frame)
    var t := Label3D.new()
    t.text = L10n.display(caption)
    t.font_size = 60
    t.pixel_size = scale/60.0
    t.outline_size = 0
    t.modulate = CREAM
    t.double_sided = false
    t.visibility_range_end = 70.0
    t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    t.position = p+frame.z*.19
    t.rotation.y = side
    _station_parent.add_child(t)

func _platforms() -> void:
    # Single uninterrupted collision surface. Fine ceramic grout and inlaid lines
    # are shaded on the floor, avoiding thousands of individual tile meshes.
    _builder.barrier(Vector3(0,-.55,0),Vector3(44,1.1,334))
    var floor_mesh := BoxMesh.new()
    floor_mesh.size = Vector3(44,1.1,334)
    var floor_instance := MeshInstance3D.new()
    floor_instance.mesh = floor_mesh
    var shader := Shader.new()
    shader.code = """shader_type spatial;
varying vec3 world_p;
void vertex(){ world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float line_at(float x, float c, float w, float aa) {
    return 1.0 - smoothstep(w, w+aa, abs(x-c));
}
void fragment(){
    vec2 p = world_p.xz;
    float x = abs(p.x);
    vec2 tile = p * 0.74;
    vec2 edge = abs(fract(tile) - 0.5);
    float aa = clamp(fwidth(tile.x) + fwidth(tile.y),0.002,0.22);
    float grout = smoothstep(0.487-aa,0.5,max(edge.x,edge.y)) * (1.-smoothstep(.045,.20,aa));
    float chess = mod(floor(tile.x)+floor(tile.y),2.0);
    float veins = sin(p.x*4.+p.y*2.+sin(p.x*.9+p.y*1.9))*.007;
    vec3 ivory = vec3(.63,.553,.411);
    vec3 sea = vec3(.056,.157,.16);
    vec3 stone = mix(ivory,vec3(.39,.381,.29),chess*.42);
    if (x>8.6) stone = mix(vec3(.37,.269,.197),vec3(.61,.47,.33),chess*.38);
    if (x>19.65) stone = vec3(.22,.225,.21);
    if (x<2.1) stone = mix(sea,vec3(.084,.245,.238),chess*.75);
    if (x>8.2 && x<8.65) stone = sea;
    float inlay = max(line_at(x,2.25,.056,aa),line_at(x,2.55,.034,aa));
    inlay = max(inlay,line_at(x,8.35,.052,aa));
    inlay = max(inlay,line_at(x,20.52,.092,aa));
    vec2 local = vec2(p.x, mod(p.y+3.,6.)-3.);
    float diamond = abs(local.x)+abs(local.y);
    inlay = max(inlay,line_at(diamond,.61,.038,aa));
    inlay = max(inlay,line_at(diamond,.2,.05,aa));
    stone = mix(stone,vec3(.93,.584,.182),inlay);
    float frame = 1.0-.12*pow(abs(sin(p.y*.17453)),18.);
    ALBEDO = stone * (1.0 - .28 * grout) * frame + vec3(veins);
    ROUGHNESS = .58;
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    floor_instance.material_override = mat
    floor_instance.position.y = -.55
    home.add_child(floor_instance)
    for side in [-1,1]:
        var s:=float(side)
        _builder.barrier(Vector3(s*21.85,4,0), Vector3(.3,10,334))
        _builder.barrier(Vector3(0,4,s*165), Vector3(44,10,.4))
        _box(Vector3(s*36,-1.45,0),Vector3(28,1.1,422),SLATE)
        _box(Vector3(s*34,-.5,0),Vector3(8.7,1,336),TILE)
        for edge in [21.72,29.9,38.1]:
            _box(Vector3(s*edge,.012,0),Vector3(.32,.045,334),LIGHT_GOLD)
            _box(Vector3(s*edge,-.25,0),Vector3(.42,.48,334),STONE)
        # Platform railings are visible, keeping the moving track safe.
        for y in [.31,1.01]:
            _box(Vector3(s*21.8,y,0),Vector3(.075,.085,332),BRASS if y>.8 else IRON,METAL)
        for j in range(-55,56):
            _box(Vector3(s*21.8,.53,3*j),Vector3(.095,1.04,.095),IRON,METAL)
        for xx in [26.0,42.0]:
            var x:float = s*xx
            for z in range(-164,166,2):
                _box(Vector3(x,-.80,z),Vector3(3.42,.19,.32),WOOD)
                _box(Vector3(x,-.80,z+1),Vector3(3.42,.19,.32),WOOD)
            for rail in [-1.12,1.12]:
                _box(Vector3(x+rail,-.64,0),Vector3(.17,.13,420),SLATE,METAL)
                _box(Vector3(x+rail,-.56,0),Vector3(.22,.045,420),STONE,METAL)
            for z in [-101.0,155.0]:
                _tunnel(x,z)
        _box(Vector3(s*47,6.45,25),Vector3(1,15,279),TILE)
        for j in range(-5,9):
            var p:=Vector3(s*34,0,18*j)
            _box(p+Vector3(0,3.8,0),Vector3(.4,7.6,.4),IRON,METAL)
            _bar(p+Vector3(0,5.25,0),p+Vector3(3,7.7,0),.18,BRASS)
            _bar(p+Vector3(0,5.25,0),p+Vector3(-3,7.7,0),.18,BRASS)
            _lamp(p+Vector3(0,4.2,0),.8)
            _box(Vector3(s*46.39,6.9,j*18),Vector3(.25,8,14),DARK_GLASS)
            for window in [-5,-2,2,5]:
                _box(Vector3(s*46.14,6.9,j*18+window),Vector3(.22,8,.12),BRASS,METAL)
        _box(Vector3(s*34,7.85,25),Vector3(9,.28,260),IRON,ROOF)
        for j in [-1,1]:
            _box(Vector3(s*34+j*4.5,7.81,25),Vector3(.13,.25,260),BRASS,METAL)

func _tunnel(x:float,z:float) -> void:
    var p := Vector3(x,3.15,z)
    var inside := 1.0 if z>0 else -1.0
    _box(p+Vector3(0,5.64,0),Vector3(15,3.4,1.7),SLATE)
    for s in [-1,1]:
        _box(p+Vector3(s*5.8,-.4,0),Vector3(4.10,7.8,1.7),SLATE)
        _box(p+Vector3(s*3.75,-1.82,-inside),Vector3(.48,4.36,.51),STONE)
    _arc(p-Vector3(0,0,inside),3.7,4.5,.57,STONE,14,.60)
    _arc(p-Vector3(0,0,inside*1.31),3.48,4.3,.12,BRASS,14,.13)
    # A screened bore conceals the service loop at the end of each line.
    _box(p+Vector3(0,4.6,inside*37),Vector3(8,.72,73),INK)
    for s in [-1,1]:
        _box(p+Vector3(s*3.9,-.15,inside*37),Vector3(.25,9,73),INK)
    _box(p+Vector3(0,0,inside*36),Vector3(7.85,9,.35),NIGHT,GLOW)
    for j in range(4):
        _arc(p+Vector3(0,0,inside*(3+j*4)),3.66,4.1,.19,IRON,9)
        _box(p+Vector3(0,3.9,inside*(3+j*4)),Vector3(.62,.10,.46),AMBER,GLOW)

func _lamp(p:Vector3,k:float) -> void:
    _cyl(p,.29*k,1.02*k,CREAM,GLOW)
    for side in [-1,1]:
        _cyl(p+Vector3(0,side*.54*k,0),.42*k,.13*k,BRASS)
        _cyl(p+Vector3(0,side*.67*k,0),.23*k,.14*k,IRON)
        _box(p+Vector3(side*.3*k,0,0),Vector3(.055,1.05,.055)*k,IRON,METAL)

func _arch(z:float,large:bool) -> void:
    var h:=9.4 if large else 7.7
    var rise:=14.2 if large else 9.0
    for s in [-1,1]:
        var x:float=s*20.8
        _solid(Vector3(x,h*.5,z),Vector3(.59,h,.65),IRON,METAL)
        _box(Vector3(x,.45,z),Vector3(1,.9,.98),STONE)
        for y in [.9,h-.35,h]:
            _box(Vector3(x,y,z),Vector3(.92,.2,.93),BRASS,METAL)
        _bar(Vector3(x,h-2.6,z),Vector3(x*.79,h+rise*.45,z),.3,STEEL)
    var p:=Vector3(0,h,z)
    _arc(p,20.8,rise,.29,IRON,24,.44)
    _arc(p,20.35,rise-1.08,.16,STEEL,24,.32)
    for i in range(24):
        var a:=PI*i/24
        var b:=PI*(i+1)/24
        _bar(p+Vector3(20.8*cos(a),rise*sin(a),0),p+Vector3(20.35*cos(b),(rise-1.08)*sin(b),0),.093,BRASS)
    for s in [-1.0,1.0]:
        var x:float=s*9.5
        var from_y:=h+rise*.89
        var to_y:=h+.05
        _bar(Vector3(x,from_y,z), Vector3(x,to_y+.8,z),.058,BRASS)
        _lamp(Vector3(x,to_y,z),1.2)
        _ring(Vector3(x,to_y,z),1.13,.061,BRASS,12)

func _roof(z:float,length:float,h:float,rise:float) -> void:
    for i in range(20):
        var a:=PI*i/20.0
        var d:=PI*(i+1)/20.0
        var first:=Vector3(20.8*cos(a),h+rise*sin(a),z)
        var last:=Vector3(20.8*cos(d),h+rise*sin(d),z)
        _bar(first,last,.06,Color("#82cfd6"),GLASS,length)
        _box(first,Vector3(.13,.15,length),BRASS if i%5==0 else STEEL,ROOF)
    _box(Vector3(0,h+rise+.25,z),Vector3(1.08,.48,length),IRON,ROOF)

func _bench(p:Vector3,side:float) -> void:
    for k in range(4):
        _box(p+Vector3(side*(k*.22-.31),.48,0),Vector3(.184,.10,4.8),WOOD)
    for k in range(3):
        _box(p+Vector3(side*.48,.71+k*.19,0),Vector3(.11,.15,4.8),WOOD)
    for k in [-1,1]:
        _box(p+Vector3(0,.23,k*1.9),Vector3(.68,.48,.12),IRON,METAL)
        _box(p+Vector3(side*.47,.65,k*1.9),Vector3(.12,1.08,.12),IRON,METAL)
        _box(p+Vector3(0,.81,k*1.9),Vector3(.99,.1,.11),BRASS,METAL)
    _builder.barrier(p+Vector3(0,.49,0),Vector3(1.04,.98,4.78))

func _cases(p:Vector3,quantity:int) -> void:
    for i in range(quantity):
        var sx:=1.52-i*.16
        var q:=p+Vector3(i*.11,.31+i*.6,0)
        _box(q,Vector3(sx,.58,.91),[WOOD,RED,EMERALD][i%3])
        for s in [-1,1]: _box(q+Vector3(s*sx*.33,0,0),Vector3(.083,.61,.96),BRASS,METAL)
        _box(q+Vector3(0,0,.49),Vector3(.34,.10,.10),LIGHT_GOLD,METAL)
    _builder.barrier(p+Vector3(0,quantity*.3,0),Vector3(1.54,quantity*.6,.91))

func _palm(p:Vector3) -> void:
    _cyl(p+Vector3(0,.49,0),.58,.98,TILE,PLAIN)
    _cyl(p+Vector3(0,.95,0),.69,.2,BRASS)
    _cyl(p+Vector3(0,1.65,0),.09,1.66,WOOD,PLAIN)
    for j in range(8):
        var a:=j*TAU/8
        var mid:=p+Vector3(.65*cos(a),2.8+.11*(j%3),.65*sin(a))
        var tip:=p+Vector3(1.36*cos(a),2.25+.19*(j%3),1.36*sin(a))
        _bar(p+Vector3(0,2.31,0),mid,.21,FERN,PLAIN,.27)
        _bar(mid,tip,.16,STEEL if j%3==0 else FERN,PLAIN,.24)
    _builder.barrier(p+Vector3(0,.8,0),Vector3(1.12,1.6,1.12))

func _hall() -> void:
    _roof(119,90,9.4,14.2)
    for z in [75,93,111,129,147,163]: _arch(z,true)
    # Destination windows framed by the main station clock.
    _box(Vector3(0,7.16,93),Vector3(40.2,.53,.9),IRON,METAL)
    _box(Vector3(0,6.85,93),Vector3(40.8,.14,1.08),BRASS,METAL)
    _box(Vector3(0,7.51,93),Vector3(40.1,.22,1.08),BRASS,METAL)
    for s in [-1,1]:
        var x:=float(s)*11.15
        _solid(Vector3(x,3.54,93),Vector3(.76,7.08,.88),IRON,METAL)
        for h in [.38,6.53]: _box(Vector3(x,h,93),Vector3(1.09,.68,1.14),BRASS,METAL)
        _bar(Vector3(x,4.3,93),Vector3(x*.75,7.08,93),.23,BRASS)
        _bar(Vector3(x,4.3,93),Vector3(x*1.25,7.08,93),.23,BRASS)
        _bar(Vector3(x,7.4,93),Vector3(x,19.8,93),.25,IRON)
        for i in range(5):
            var xx:float=s*(6.65+i*2.7)
            var top:=9.4+13.3*sqrt(maxf(.0,1.0-xx*xx/(20.3*20.3)))
            _box(Vector3(xx,(top+7.64)*.5,93),Vector3(.15,top-7.64,.15),BRASS,METAL)
            if i<4:
                _box(Vector3(xx+s*1.30,(top+7.64)*.5-.56,93),Vector3(2.40,top-8.76,.075),WATER,GLASS)
        _sign(Vector3(s*15.8,5.92,93.08),"QUAI  1" if s>0 else "QUAI  2",5.5,.72)
        _waiting_room(float(s))
        _ticket_booth(float(s))
        _palm(Vector3(s*10.4,0,124.5))
        _cases(Vector3(s*18.7,0,126.2),2)
        _bench(Vector3(s*19.5,0,136),s)
    _sign(Vector3(0,5.82,93.15),"QUAIS   •   ATELIERS",12.5,.78)
    _box(Vector3(0,6.3,165),Vector3(44,13.3,.55),STONE)
    _arc(Vector3(0,9.4,164.5),20.8,14.2,.35,IRON,30,.48)
    for i in range(-10,11):
        var x:=i*1.92
        var top:=9.4+14*sqrt(1.0-x*x/(20.8*20.8))
        _box(Vector3(x,top*.5,164.38),Vector3(1.74,top-.24,.13),DARK_GLASS)
        _box(Vector3(x,6.3,164.24),Vector3(1.79,.15,.13),BRASS,METAL)
    _medallion(Vector3(0,.027,116),4.6)
    _medallion(Vector3(0,.027,141),3.7)

func _waiting_room(s:float) -> void:
    # Paired waiting rooms open to the central axis and towards the kiosks.
    var p:=Vector3(s*15.76,0,103)
    _box(p+Vector3(0,4.44,0),Vector3(9.03,.22,14.2),IRON,ROOF)
    _box(p+Vector3(0,4.20,0),Vector3(9.12,.19,14.35),BRASS,METAL)
    _solid(p+Vector3(0,.67,-6.8),Vector3(8.5,1.34,.34),WOOD)
    _box(p+Vector3(0,2.59,-6.8),Vector3(8.5,2.56,.11),WATER,GLASS)
    for i in range(5):
        _box(p+Vector3(-4.2+i*2.10,2.7,-6.8),Vector3(.15,2.76,.2),IRON,METAL)
    for side in [-1,1]:
        for end in [-1,1]:
            var q:=p+Vector3(side*4.27,0,end*6.79)
            _solid(q+Vector3(0,2.06,0),Vector3(.26,4.15,.26),IRON,METAL)
            _cyl(q+Vector3(0,3.84,0),.28,.25,BRASS)
    _bench(p+Vector3(s*3.47,0,0),s)
    _cases(p+Vector3(-s*2.9,0,-5),2)
    _lamp(p+Vector3(0,3.47,0),.72)
    _sign(p+Vector3(0,3.61,6.91),"SALLE D’ATTENTE",7.01,.60)

func _ticket_booth(s:float) -> void:
    var p:=Vector3(s*15,0,149)
    _solid(p+Vector3(0,1.9,0),Vector3(8.8,3.8,4.6),WOOD)
    _box(p+Vector3(0,4.04,0),Vector3(9.5,.31,5.3),BRASS,METAL)
    _box(p+Vector3(0,4.35,0),Vector3(9.4,.28,5.2),EMERALD,METAL)
    _box(p+Vector3(0,1.03,-2.36),Vector3(8.8,.16,.46),STONE)
    for x in [-2.9,0,2.9]:
        _box(p+Vector3(x,2.29,-2.34),Vector3(2.45,2.02,.16),DARK_GLASS)
        for i in range(-2,3):
            _box(p+Vector3(x+i*.46,2.18,-2.45),Vector3(.052,1.78,.075),BRASS,METAL)
    _sign(p+Vector3(0,3.82,-2.77),"BILLETS" if s>0 else "BAGAGES",5.70,.69,PI)

func _medallion(p:Vector3,r:float) -> void:
    # Brass compass inlaid in green enamel, flush with the tiled floor.
    _cyl(p,r,.024,BRASS,METAL,Vector3.UP,true)
    _cyl(p+Vector3.UP*.016,r*.95,.023,INK,PLAIN,Vector3.UP,true)
    _ring(p+Vector3.UP*.03,r*.83,.067,BRASS,36,Vector3.RIGHT,Vector3.BACK)
    for i in range(16):
        var a:=TAU*i/16
        var dir:=Vector3(cos(a),0,sin(a))
        var tip:=p+Vector3.UP*.04+r*(.79 if i%2==0 else .60)*dir
        var base:=p+Vector3.UP*.04+r*.24*dir
        var side:=dir.cross(Vector3.UP)*r*.085
        _bar(base+side,tip,.074,BRASS)
        _bar(base-side,tip,.08,LIGHT_GOLD)
    _cyl(p+Vector3.UP*.054,r*.21,.04,LIGHT_GOLD,METAL,Vector3.UP,true)
    _cyl(p+Vector3.UP*.079,r*.165,.023,WATER,GLOW,Vector3.UP,true)

func _gallery() -> void:
    _roof(-9.5,169,7.7,9)
    for z in range(-87,75,18):
        _arch(z,false)
        for s in [-1,1]:
            var p:=Vector3(s*19,0,z)
            if z in [57,3,-69]:
                _bench(p,s)
                _palm(p+Vector3(0,0,3.6))
            if z in [39,-15,-87]:
                _cases(p+Vector3(0,0,3.8),2)
            if z in [57,3,-69]:
                _sign(p+Vector3(-s*1.6,4.9,0),"QUAI  1" if s>0 else "QUAI  2",4.45,.64)
                _bar(p+Vector3(-s*1.6,5.3,0),p+Vector3(-s*1.6,10.45,0),.070,BRASS)
    for i in range(2):
        var z:=31.0-i*73.0
        for s in [-1,1]:
            _box(Vector3(s*13,1.7,z),Vector3(.18,3.4,.18),IRON,METAL)
            _lamp(Vector3(s*13,3.35,z),.7)
            _builder.barrier(Vector3(s*13,1.5,z),Vector3(.25,3,.25))
    _medallion(Vector3(0,.026,31),3.21)
    _medallion(Vector3(0,.026,-57),3.21)
    for s in [-1,1]:
        # Side trip signs and station maps.
        var q:=Vector3(s*18,0,83)
        _solid(q+Vector3(0,1.5,0),Vector3(4.4,3.0,.4),IRON,METAL)
        _box(q+Vector3(0,1.65,.25),Vector3(4.08,2.3,.05),INK)
        for j in range(4):
            _box(q+Vector3(0,1.+j*.41,.304),Vector3(3.47,.05,.05),[WATER,AMBER,RED,CREAM][j],GLOW)
            for k in range(4):
                _cyl(q+Vector3(-1.5+k*.91+j*.12,1+j*.41,.35),.084,.055,CREAM,GLOW,Vector3.BACK)

func _workshops() -> void:
    for s in [-1,1]:
        var p:=Vector3(s*15.47,0,-27 if s==1 else -57)
        _box(p+Vector3(0,5.85,0),Vector3(9.85,.32,19.65),IRON,ROOF)
        for side in [-1,1]:
            var z:float = side*9.3
            # Wide openings facing the promenade and a brick end wall.
            _solid(p+Vector3(0,1.85,z),Vector3(9.3,3.7,.45),TILE)
            _box(p+Vector3(0,4.55,z),Vector3(9.2,1.7,.19),DARK_GLASS)
            for j in range(7):
                _box(p+Vector3(-4.45+j*1.48,4.57,z),Vector3(.1,1.95,.36),BRASS,METAL)
            for j in [-1,1]:
                _solid(p+Vector3(j*4.55,2.87,z),Vector3(.43,5.74,.65),IRON,METAL)
        _solid(p+Vector3(s*4.56,2.84,0),Vector3(.27,5.7,18.55),IRON)
        _sign(p+Vector3(0,3.72,9.63),"ATELIER  EST" if s==1 else "ATELIER  OUEST",7.26,.68)
        _sign(p+Vector3(-s*4.89,4.94,0),"ATELIER  EST" if s==1 else "ATELIER  OUEST",7.26,.68,-s*PI*.5)
        for j in [-1,1]:
            var q:=p+Vector3(s*3.23,0,j*4.7)
            _solid(q+Vector3(0,.56,0),Vector3(1.37,1.12,5.45),WOOD)
            _box(q+Vector3(0,1.2,0),Vector3(1.47,.20,5.57),BRASS,METAL)
            for k in range(6):
                _cyl(q+Vector3(0,1.54,k*.8-2.0),.14+.025*(k%3),.45,[BRASS,SLATE,COPPER][k%3])
            # Wall racks and railway stock inside the workshop.
            _gear(q+Vector3(s*.86,3.45,0),1.2,Vector3.BACK,Vector3.UP,Vector3.RIGHT)
            _lamp(q+Vector3(-s*2.9,4.6,0),1.0)
        _cases(p+Vector3(-s*2.9,0,-7.3),3)
        _cases(p+Vector3(s*2.3,0,7.64),2)
        # Hanging brass service hoist.
        _box(p+Vector3(0,5.5,0),Vector3(.32,.43,18.5),BRASS,METAL)
        _box(p+Vector3(0,5.3,-4.7),Vector3(2.28,.97,1.03),COPPER,METAL)
        for k in [-1,1]:
            _bar(p+Vector3(k*.34,5,-4.7),p+Vector3(k*.34,3.27,-4.7),.059,SLATE)
        _ring(p+Vector3(0,3.14,-4.7),.37,.11,BRASS,12)

func _gear(p:Vector3,r:float,u:Vector3,v:Vector3,axis:Vector3) -> void:
    _ring(p,r*.8,r*.16,BRASS,24,u,v)
    _cyl(p,r*.23,.47,COPPER,METAL,axis)
    for i in range(16):
        var d:=u*cos(TAU*i/16)+v*sin(TAU*i/16)
        _bar(p+d*r*.8,p+d*r,r*.16,BRASS)
        if i%2==0:_bar(p,p+d*r*.79,r*.105,BRASS)

func _roundhouse() -> void:
    # Two colonnades around a large brass turntable and the exit to the next world.
    for z in [-95,-100,-105]:
        _arc(Vector3(0,4,z),19,10.7,.56,IRON,24,.92)
        for s in [-1,1]:
            _solid(Vector3(19*s,2,z),Vector3(.74,4,.83),IRON,METAL)
            _lamp(Vector3(s*15,7.68,z),1.24)
    _sign(Vector3(0,8.5,-95),"ROTONDE",7.3,.79)
    for s in [-1,1]:
        _bar(Vector3(2.5*s,9,-95),Vector3(2.5*s,14.29,-95),.11,BRASS)
    var center:=Vector3(0,0,-125)
    _medallion(center+Vector3.UP*.027,12)
    var roof_center:=center+Vector3.UP*9.8
    for ring in range(4):
        var limit:=ring*PI/9.0
        _ring(roof_center+Vector3.UP*12*sin(limit),20*cos(limit),.34,BRASS if ring%2==1 else IRON,36,Vector3.RIGHT,Vector3.BACK)
    for i in range(24):
        var v:=Vector3(cos(TAU*i/24),0,sin(TAU*i/24))
        var p:=center+v*20
        if absf(v.x)>.43:
            _solid(p+Vector3.UP*4.9,Vector3(.78,9.8,.78),IRON,METAL)
            for y in [.65,9.3]: _cyl(p+Vector3.UP*y,.78,.42,BRASS)
            _lamp(p+Vector3.UP*4-v*.62,1.1)
        for j in range(8):
            var a:=j*PI/16.0
            var b:=(j+1)*PI/16.0
            _bar(roof_center+Vector3.UP*12*sin(a)+v*20*cos(a),roof_center+Vector3.UP*12*sin(b)+v*20*cos(b),.23,STEEL)
    _ring(roof_center+Vector3.UP*11.4,5.5,.52,BRASS,32,Vector3.RIGHT,Vector3.BACK)
    _arc(Vector3(0,5,-157),8.65,7.5,.77,BRASS,24,.76)
    for s in [-1,1]:
        _solid(Vector3(s*14.75,6,-157),Vector3(13.5,12,1.7),SLATE)
        _gear(Vector3(s*13.9,6.45,-155.6),4.38,Vector3.RIGHT,Vector3.UP,Vector3.BACK)
        _box(Vector3(s*8.46,2.46,-156.3),Vector3(.76,5.2,.78),BRASS,METAL)
    _box(Vector3(0,8.0,-165.36),Vector3(44,17.1,.63),DARK_GLASS)

func _clock() -> void:
    var root := _node(home,"Horloge monumentale",CLOCK_POS)
    _begin(root)
    _cyl(Vector3.ZERO,5.75,1.08,IRON,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,0,.53),5.41,.22,BRASS,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,0,.68),5.08,.18,INK,PLAIN,Vector3.BACK,true)
    _cyl(Vector3(0,0,.83),4.87,.15,CREAM,GLOW,Vector3.BACK,true)
    _ring(Vector3(0,0,.94),3.12,.08,COPPER,48)
    _ring(Vector3(0,0,.95),4.60,.064,IRON,60)
    _ring(Vector3(0,0,.95),3.28,.046,BRASS,48)
    for i in range(60):
        var a:=TAU*i/60
        var dir:=Vector3(sin(a),cos(a),0)
        _bar(dir*4.74+Vector3.BACK*.96,dir*(4.41 if i%5==0 else 4.57)+Vector3.BACK*.96,.096 if i%5==0 else .058,INK,PLAIN)
        if i%5==0:
            _ell(dir*5.53+Vector3.BACK*.62,Vector3.ONE*.26,LIGHT_GOLD,GLOW)
            _bar(dir*2.85+Vector3.BACK*.94,dir*3.06+Vector3.BACK*.94,.135,BRASS)
    # Roman chapter ring. Each stroke is part of the static batch, avoiding
    # twelve extra labels, their layout work and font atlas on the mobile GPU.
    var numerals:=["XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI"]
    for i in range(12):
        var a:=TAU*i/12
        var dir:=Vector3(sin(a),cos(a),0)
        var code:String=numerals[i]
        var tangent:=Vector3(cos(a),-sin(a),0)
        for k in range(code.length()):
            var p:=3.88*dir+Vector3.BACK*.97+tangent*(float(k)-(code.length()-1)*.5)*.37
            var up:=dir*.44
            var u:=tangent*.134
            if code[k]=="I": _bar(p-up,p+up,.10,INK,PLAIN)
            elif code[k]=="X":
                _bar(p-up-u,p+up+u,.089,INK,PLAIN)
                _bar(p-up+u,p+up-u,.089,INK,PLAIN)
            elif code[k]=="V":
                _bar(p-up,p+up+u,.093,INK,PLAIN)
                _bar(p-up,p+up-u,.093,INK,PLAIN)
    for s in [-1,1]:
        _gear(Vector3(s*7.58,-1.7,.76),2.02,Vector3.RIGHT,Vector3.UP,Vector3.BACK)
        _bar(Vector3(s*3.5,4.2,0),Vector3(s*3.5,10.64,0),.16,BRASS)
    _cyl(Vector3.BACK*1.52,.41,.31,BRASS,METAL,Vector3.BACK,true)
    _cyl(Vector3.BACK*1.75,.22,.21,COPPER,METAL,Vector3.BACK)
    _flush()
    for i in range(3):
        var hand:=_node(root,["Seconde","Minute","Heure"][i],Vector3.BACK*(1.4-i*.19))
        var length:float=[4.4,3.98,2.77][i]
        var width:float=[.074,.17,.265][i]
        var tint:Color=[RED,IRON,INK][i]
        _begin(hand)
        _box(Vector3(0,length*.4,0),Vector3(width,length*1.06,.091),tint)
        _box(Vector3(0,length*.92,0),Vector3(width*1.64,width*1.64,.11),tint,PLAIN,Basis(Vector3.BACK,PI*.25))
        _flush()
        clock_hands.append(hand)
    _timepiece()

func _timepiece() -> void:
    clock_hands[0].rotation.z = -TAU*(26+clock_time)/60.0
    clock_hands[1].rotation.z = -TAU*(10+clock_time/60.0)/60.0
    clock_hands[2].rotation.z = -TAU*(9.0+10.0/60.0+clock_time/3600.0)/12.0

func _trains() -> void:
    special_train=_node(home,"Express du conducteur",Vector3(TRACK_X,0,REST_Z))
    special_train.set_meta("special",true)
    _engine(special_train,EMERALD,true)
    special_train.set_meta("platform",1)
    red_train=_node(home,"Train rouge du quai 2",Vector3(-TRACK_X,0,RED_REST_Z))
    red_train.rotation.y=PI
    red_train.set_meta("platform",2)
    _engine(red_train,SCARLET,true)
    # The inner tracks must be clear end to end. Four parked trains occupy
    # the outer tracks, with a full carriage length between parked consists.
    var locations:=[Vector3(-42,0,-13),Vector3(42,0,45),Vector3(-42,0,-88),Vector3(42,0,-72)]
    for i in range(locations.size()):
        var t:=_node(home,"Rame à quai %d"%(i+1),locations[i])
        if i==1: t.rotation.y=PI
        _engine(t,[STEEL,WOOD,SLATE,RED][i],false)
        parked_trains.append(t)
    _steam()

func _engine(t:Node3D,paint:Color,powered:bool) -> void:
    # All vehicle parts are modelled in train-local coordinates with the
    # locomotive nose towards -Z. Bodies, wheels and connecting rods are distinct.
    _begin(t)
    _box(Vector3(0,.84,0),Vector3(3.35,.43,11.38),INK,METAL)
    _box(Vector3(0,1.08,0),Vector3(3.67,.16,11.45),COPPER,METAL)
    _cyl(Vector3(0,2.22,-1.22),1.29,7.36,paint,METAL,Vector3.BACK,true)
    for i in range(5):
        _cyl(Vector3(0,2.22,-4.7+i*1.67),1.315,.138,BRASS,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,2.22,-4.98),1.28,.26,IRON,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,2.22,-5.17),1.13,.14,BRASS,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,2.22,-5.29),.98,.14,SLATE,METAL,Vector3.BACK,true)
    _cyl(Vector3(0,2.22,-5.42),.34,.12,AMBER,GLOW,Vector3.BACK)
    _box(Vector3(0,.48,-5.64),Vector3(3.43,.41,.44),RED,METAL)
    for x in [-1.22,1.22]:
        _cyl(Vector3(x,.48,-5.96),.29,.49,INK,METAL,Vector3.BACK)
        _cyl(Vector3(x,1.47,-5.32),.21,.41,CREAM,GLOW,Vector3.BACK)
    for j in range(-4,5):
        _bar(Vector3(j*.36,.51,-5.69),Vector3(j*.41,-.31,-6.47+absf(j)*.11),.105,IRON)
    _cyl(Vector3(0,3.96,-3.78),.45,1.37,IRON)
    _cyl(Vector3(0,4.66,-3.78),.67,.28,BRASS)
    _cyl(Vector3(0,4.8,-3.78),.52,.085,INK)
    for z in [-1.29,.61]:
        _ell(Vector3(0,3.54,z),Vector3(1.05,1.24,1.05),BRASS,METAL)
        _cyl(Vector3(0,3.71,z),.58,.12,COPPER)
    _box(Vector3(0,2.37,3.9),Vector3(3.15,2.86,3.33),paint,METAL)
    _box(Vector3(0,3.83,3.9),Vector3(3.56,.23,3.8),BRASS,METAL)
    _box(Vector3(0,4.05,3.9),Vector3(3.73,.27,3.97),INK,METAL)
    for s in [-1.,1.]:
        _box(Vector3(s*1.608,2.94,3.89),Vector3(.09,1.25,2.76),AMBER if powered else DARK_GLASS,GLOW if powered else PLAIN)
        for j in range(-1,2):
            _box(Vector3(s*1.67,2.94,3.89+j*1.35),Vector3(.09,1.31,.10),BRASS,METAL)
        _box(Vector3(s*1.69,2.23,3.90),Vector3(.08,.09,3.11),LIGHT_GOLD,METAL)
        _cyl(Vector3(s*1.28,1.72,-1.2),.11,7.28,BRASS,METAL,Vector3.BACK)
        _box(Vector3(s*1.43,1.43,-1.29),Vector3(.088,.09,7.5),BRASS,METAL)
        for z in [-3.1,-.74,1.62]:
            _bar(Vector3(s*1.42,.78,z),Vector3(s*1.28,2.34,z),.11,COPPER)
        # Emblem on the cab door.
        _cyl(Vector3(s*1.668,1.69,3.87),.39,.10,BRASS,METAL,Vector3.RIGHT)
        _cyl(Vector3(s*1.76,1.69,3.87),.24,.104,(AMBER if t==red_train else WATER) if powered else INK,GLOW if powered else PLAIN,Vector3.RIGHT)
        if t==red_train:
            _box(Vector3(1.295*s,2.24,-1.23),Vector3(.06,.12,7.23),LIGHT_GOLD,METAL)
    for z in [-4.6,3.6,4.98,7.22,9.42]:
        for side in [-1.,1.]:
            _cyl(Vector3(side*1.2,RAIL_Y+.53,z),.53,.39,INK,METAL,Vector3.RIGHT)
            _cyl(Vector3(side*1.42,RAIL_Y+.53,z),.27,.09,BRASS,METAL,Vector3.RIGHT)
    # Coal tender and articulated passenger carriages.
    _box(Vector3(0,1.05,8.35),Vector3(3.19,1.84,4.70),paint,METAL)
    _box(Vector3(0,1.94,8.35),Vector3(3.34,.16,4.84),BRASS,METAL)
    for i in range(9):
        _ell(Vector3(i%3-.97,2.04+sin(i)*.07,6.9+floorf(i/3.0)*1.41),Vector3(1.30,.72,1.83),SLATE)
    for j in range(2):
        var p:=Vector3(0,0,16.9+12.48*j)
        _box(p+Vector3.UP*1.99,Vector3(3.5,3.13,11.9),paint,METAL)
        _box(p+Vector3.UP*3.61,Vector3(3.82,.31,12.25),INK,METAL)
        _box(p+Vector3.UP*3.83,Vector3(3.11,.16,12.08),SLATE,METAL)
        _box(p+Vector3(0,1.35,-6.1),Vector3(2.2,2.25,.78),INK)
        for side in [-1.,1.]:
            if t==red_train:
                _box(p+Vector3(side*1.77,1.12,0),Vector3(.085,.18,11.87),LIGHT_GOLD,METAL)
            for y in [1.71,3.31]:
                _box(p+Vector3(side*1.79,y,0),Vector3(.073,.092,11.91),LIGHT_GOLD,METAL)
            for k in range(-3,4):
                _box(p+Vector3(side*1.784,2.54,k*1.42),Vector3(.067,1.20,1.18),AMBER if (k+j)%3!=0 else STONE,GLOW)
            for end in [-1.,1.]:
                _box(p+Vector3(side*1.81,1.99,end*5.43),Vector3(.12,2.84,.89),WOOD)
                _box(p+Vector3(side*1.87,2.54,end*5.43),Vector3(.072,1.20,.69),AMBER,GLOW)
                for k in [-1.,1.]:
                    _cyl(p+Vector3(side*1.18,RAIL_Y+.54,end*4.09+k*.65),.54,.38,INK,METAL,Vector3.RIGHT)
                    _cyl(p+Vector3(side*1.4,RAIL_Y+.54,end*4.09+k*.65),.24,.06,COPPER,METAL,Vector3.RIGHT)
    if not powered:
        for i in range(3):
            _wheel_pair(Vector3(0,RAIL_Y+.96,-2.58+i*2.12),false)
        _flush()
        return
    _flush()
    for i in range(3):
        var axle:=_node(t,"Essieu moteur %d"%(i+1),Vector3(0,RAIL_Y+.96,-2.58+i*2.12))
        _begin(axle)
        _wheel_pair(Vector3.ZERO,true)
        _flush()
        if t==red_train: red_drive_wheels.append(axle)
        else: drive_wheels.append(axle)
    var rod:=_node(t,"Bielles motrices")
    if t==red_train: red_piston=rod
    else: piston=rod
    _begin(rod)
    for side in [-1.,1.]:
        _box(Vector3(1.692*side,0,-.46),Vector3(.122,.15,4.53),LIGHT_GOLD,METAL)
        for i in range(3):
            _cyl(Vector3(1.70*side,0,-2.58+i*2.12),.141,.186,COPPER,METAL,Vector3.RIGHT)
    _flush()
    rod.position.y=RAIL_Y+.96+.55

func _wheel_pair(p:Vector3,detailed:bool) -> void:
    for s in [-1.,1.]:
        _cyl(p+Vector3.RIGHT*s*1.18,.96,.34,INK,METAL,Vector3.RIGHT,detailed)
        _cyl(p+Vector3.RIGHT*s*1.38,.872,.09,COPPER,METAL,Vector3.RIGHT,detailed)
        _cyl(p+Vector3.RIGHT*s*1.44,.737,.081,SLATE,METAL,Vector3.RIGHT,detailed)
        _cyl(p+Vector3.RIGHT*s*1.54,.228,.23,BRASS,METAL,Vector3.RIGHT)
        for i in range(6):
            _box(p+Vector3.RIGHT*s*1.49,Vector3(.08,1.54,.079),BRASS,METAL,Basis(Vector3.RIGHT,PI*i/6.0))

func _signal(p:Vector3,title:String,side:float) -> StandardMaterial3D:
    var n:=_node(home,"Sémaphore "+title,p)
    _begin(n)
    _cyl(Vector3(0,1.7,0),.102,3.4,IRON)
    _box(Vector3(0,3.47,0),Vector3(.36,1.54,1.11),INK,METAL)
    _cyl(Vector3(-.2*side,3.49,0),.404,.23,BRASS,METAL,Vector3.RIGHT,true)
    _sign(Vector3(-.24*side,5.28,0),title,4.92,.70,-PI*.5*side)
    _box(Vector3(0,4.65,0),Vector3(.12,.95,.15),IRON,METAL)
    _flush()
    var light:=StandardMaterial3D.new()
    light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    light.albedo_color=Color("#ff5941")
    var lens:=MeshInstance3D.new()
    lens.mesh=_shapes[BALL]
    lens.position=Vector3(-.34*side,3.49,0)
    lens.scale=Vector3(.22,.62,.62)
    lens.material_override=light
    n.add_child(lens)
    _builder.barrier(p+Vector3(0,2,0),Vector3(.32,4,.37))
    return light

func _steam() -> void:
    var shader:=Shader.new()
    shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying float fade;
void vertex(){
    vec3 widths=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*widths.x,0.),vec4(INV_VIEW_MATRIX[1].xyz*widths.y,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]);
    fade=1.-smoothstep(6.0,12.0,MODEL_MATRIX[3].y);
}
void fragment(){
    vec2 p=UV*2.0-1.0;
    float l=length(p)+.068*sin(p.x*11.+TIME)*sin(p.y*9.);
    ALBEDO=vec3(.86,.91,.94);
    ALPHA=(1.-smoothstep(.2,1.0,l))*.47*fade;
}
"""
    var mat:=ShaderMaterial.new()
    mat.shader=shader
    var quad:=QuadMesh.new()
    quad.size=Vector2.ONE
    for engine in [special_train,red_train]:
        for i in range(10):
            var plume:=MeshInstance3D.new()
            plume.mesh=quad
            plume.material_override=mat
            plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            plume.visible=false
            engine.add_child(plume)
            if engine==red_train: red_steam.append(plume)
            else: steam.append(plume)

func start_train() -> void:
    if train_running: return
    train_running=true
    for light in [signal_light,red_signal_light]: light.albedo_color=Color("#7affab")
    for puff in steam: puff.visible=true
    for puff in red_steam: puff.visible=true
    _steam_tick(steam,speed,0.0)
    _steam_tick(red_steam,red_speed,.37)

func _steam_tick(plumes:Array[MeshInstance3D],velocity:float,phase:float) -> void:
    for i in range(plumes.size()):
        var p:=fposmod(elapsed*.49+float(i)/plumes.size()+phase,1.0)
        var puff:=plumes[i]
        puff.position=Vector3(.29*sin(i*3.3+elapsed)*p,4.82+p*7.1,-3.78+p*p*(2.2+velocity*.79))
        puff.scale=Vector3.ONE*(.64+p*3.26)

func _roll(wheels:Array[Node3D],rod:Node3D,travel:float) -> void:
    var angle:float=-travel/.96
    for axle in wheels: axle.rotation.x=angle
    rod.position=Vector3(0,RAIL_Y+.96+.55*cos(angle),.55*sin(angle))

func tick(delta:float) -> void:
    clock_time+=delta
    _timepiece()
    if not train_running: return
    elapsed+=delta
    speed=minf(13.0,speed+delta*2.4)
    distance+=speed*delta
    red_speed=minf(10.5,red_speed+delta*1.85)
    red_distance+=red_speed*delta
    # The two engines face each other across the concourse on dedicated lines.
    special_train.position.z=ENTRY_Z-fposmod(ENTRY_Z-REST_Z+distance,ENTRY_Z-END_Z)
    red_train.position.z=RED_ENTRY_Z+fposmod(RED_REST_Z-RED_ENTRY_Z+red_distance,RED_END_Z-RED_ENTRY_Z)
    _roll(drive_wheels,piston,distance)
    _roll(red_drive_wheels,red_piston,red_distance)
    _steam_tick(steam,speed,0.0)
    _steam_tick(red_steam,red_speed,.37)

