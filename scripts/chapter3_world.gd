extends RefCounted
## A single connected, explorable night map. Original models remain separate from scenery.
var b: RefCounted
var stone: Material
var stone_dark: Material
var wood: Material
var roof: Material
var mist: Material
var ground: Material
var iron: Material
var light_mat: Material
var root: Node3D
var rng: RandomNumberGenerator

func build(builder: RefCounted) -> void:
    b=builder
    root=b.world
    rng=b.rng
    stone=b.color_mat("ch3_stone",Color("#687382"))
    stone_dark=b.color_mat("ch3_stone_dark",Color("#303c52"))
    wood=b.color_mat("ch3_wood",Color("#4f3e43"))
    roof=b.color_mat("ch3_roof",Color("#222d44"))
    ground=b.color_mat("ch3_path",Color("#647184"))
    iron=b.color_mat("ch3_iron",Color("#252c3b"))
    mist=b.color_mat("ch3_mist",Color("#7084aa"))
    light_mat=b.color_mat("ch3_lantern",Color("#80d8ff"),1.5)
    b._terrain(144,300,4)
    _route()
    _village()
    _forest()
    _side_paths()
    _cemetery()
    _secret_cemetery()
    _castle()
    _sign("Village abandonné",Vector3(0,0,251))
    _sign("Forêt hantée",Vector3(0,0,125))
    _sign("Immense cimetière",Vector3(0,0,-23))
    _sign("Château hanté",Vector3(0,0,-173))
    _distance_budget()

func _pos(x: float,z: float,y: float=0.0) -> Vector3:
    return b.place(x,z)+Vector3(0,y,0)

func _box(x: float,z: float,y: float,size: Vector3,mat: Material,collide: bool=false) -> Node3D:
    return b.box(_pos(x,z,y),size,mat,collide)

func _sign(title: String,p: Vector3) -> void:
    var s:=Node3D.new()
    s.name=title
    root.add_child(s)
    s.position=_pos(p.x,p.z)
    b.box(Vector3(0,.95,0),Vector3(.18,1.9,.18),wood,false,s)
    b.box(Vector3(0,2.1,0),Vector3(4.4,.75,.19),wood,false,s)
    var label:=Label3D.new()
    label.text=L10n.display(title)
    label.font_size=42
    label.outline_size=9
    label.pixel_size=.012
    label.modulate=Color("#b8e3ff")
    label.position=Vector3(0,2.12,.13)
    label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    label.visibility_range_end=50.0
    s.add_child(label)

func _lantern(x: float,z: float) -> void:
    var origin:=_pos(x,z)
    b.box(origin+Vector3(0,1.2,0),Vector3(.13,2.4,.13),iron,true)
    b.box(origin+Vector3(0,2.5,0),Vector3(.38,.52,.38),light_mat)
    b.box(origin+Vector3(0,2.85,0),Vector3(.52,.13,.52),iron)
    b.box(origin+Vector3(0,2.18,0),Vector3(.52,.13,.52),iron)

func _route() -> void:
    for z in range(-276,281,12):
        # Distinct stepping stones rather than a single giant plane over the terrain.
        for x in [-2.7,0.0,2.7]:
            var p:=_pos(x,float(z),.026)
            b.box(p,Vector3(2.5,.075,7.8),ground,false)
        if z%36==0 and z>-173:
            _lantern(-6.5,z)
            _lantern(6.5,z)

func _house(x: float,z: float,mirror: float) -> void:
    var base:=_pos(x,z)
    var h:=Node3D.new()
    root.add_child(h)
    h.position=base
    b.box(Vector3(0,.18,0),Vector3(11,.35,9),stone_dark,false,h)
    # Open entrance, roof remnants, boarded windows.
    b.box(Vector3(-5,2.0,0),Vector3(.6,4,9),stone,true,h)
    b.box(Vector3(5,2.0,0),Vector3(.6,4,9),stone,true,h)
    b.box(Vector3(0,2,-4.2),Vector3(10,4,.55),stone,true,h)
    for dx in [-3.35,3.35]:
        b.box(Vector3(dx,2,4.2),Vector3(3.3,4,.55),stone,true,h)
        b.box(Vector3(dx,2.4,4.53),Vector3(1.3,1.6,.18),roof,false,h)
        b.box(Vector3(dx,2.4,4.67),Vector3(1.65,.20,.13),wood,false,h).rotation.z=.40*mirror
    b.box(Vector3(0,3.75,4.2),Vector3(3.6,.5,.55),stone,true,h)
    for side in [-1,1]:
        var slab:Node3D=b.box(Vector3(side*2.7,4.62,0),Vector3(6.3,.32,9.7),roof,false,h)
        slab.rotation.z=-side*.37
    b.box(Vector3(3,5.3,-2),Vector3(1.2,2.4,1.2),stone_dark,false,h)
    if mirror>0: b.box(Vector3(-3.9,.35,1),Vector3(2.2,.7,1.4),wood,true,h)

func _village() -> void:
    for i in range(5):
        var z:=237.0-i*22.0
        for sign_x in [-1,1]:
            var x:=float(sign_x)*(18.0+float(i%2)*10)
            if not b._near_reserved(_pos(x,z),8):
                _house(x,z,float(sign_x))
    for x in [-34,-22,22,34]:
        for z in [141,155]:
            if not b._near_reserved(_pos(x,z),8):
                _box(x,z,.45,Vector3(4,.9,1.0),stone_dark,true)
    # Dry central well with open circulation around it.
    b.cylinder(_pos(0,194,.45),1.6,.9,stone_dark)
    b.barrier(_pos(0,194,.45),Vector3(2.8,.9,2.8))

func _tree(x: float,z: float,h: float) -> void:
    var base:=_pos(x,z)
    var node:=Node3D.new()
    root.add_child(node)
    node.position=base
    b.cylinder(Vector3(0,h*.37,0),h*.079,h*.74,wood,node,h*.048)
    b.barrier(base+Vector3(0,1.3,0),Vector3(h*.15,2.6,h*.15))
    for branch in range(3):
        var a:=float(branch)*TAU/3+rng.randf_range(-.4,.4)
        var v:=Vector3(cos(a),0,sin(a))
        var stick:MeshInstance3D=b.cylinder(Vector3(v.x*h*.14,h*.70,v.z*h*.14),h*.036,h*.37,wood,node,.02)
        stick.rotation=Vector3(v.z*.85,0,-v.x*.85)
        var twig:MeshInstance3D=b.cylinder(Vector3(v.x*h*.29,h*.87,v.z*h*.29),h*.020,h*.27,wood,node,.01)
        twig.rotation=Vector3(-v.z*.45,0,v.x*.45)

func _forest() -> void:
    # A dense but separated haunted grove; reserved rescue/pick-up clearings remain unobstructed.
    for i in range(118):
        var x:=rng.randf_range(-116,116)
        var z:=rng.randf_range(-12,133)
        var side_path_x:=-84.0+12.0*sin((119.0-z)/6.0*.27)
        if absf(x)<10 or absf(x-side_path_x)<3.0 or b._near_reserved(_pos(x,z),10): continue
        _tree(x,z,rng.randf_range(5.5,11.0))
        if i%7==0:
            b.crystal(_pos(x+2,z),rng.randf_range(.4,1.1),Color("#657ffc"))
    for x in [-13,13]:
        for z in [113,73,30,-5]:
            _lantern(x,z)
    # A few animated original fireflies in independent territories.
    for i in range(10):
        var p:=_pos(rng.randf_range(-35,35),rng.randf_range(8,108),rng.randf_range(1.3,2.5))
        var node:Node3D=b._model("res://assets/faune/insectes/Luciole-lumineuse-anime.glb",p,.38,0,true)
        if node!=null:
            b.ambient.append({"node":node,"center":p,"phase":rng.randf_range(0,TAU),"radius":2.5,"rate":.3,"flying":true,"aquatic":false,"ap":preload("res://scripts/model_assets.gd").animation_player(node)})

func _side_paths() -> void:
    # Narrow secondary path through the woodland, bending around the western edge.
    for i in range(24):
        var z:=119.0-float(i)*6.0
        var x:=-84.0+12.0*sin(float(i)*.27)
        if b._near_reserved(_pos(x,z),8): continue
        _box(x,z,.035,Vector3(3.2,.075,4.0),ground,false)

func _cemetery() -> void:
    # Wide avenue, two large grave fields, open gaps at the entrances.
    for side in [-1,1]:
        for row in range(8):
            var z:=-37.0-row*13.0
            for col in range(6):
                var x:=float(side)*(14.0+col*13.5)
                if b._near_reserved(_pos(x,z),7): continue
                _box(x,z,.12,Vector3(3.0,.22,4.9),stone_dark,true)
                _box(x,z-1.6,1.05,Vector3(1.35,1.8,.5),stone,true)
                _box(x,z-1.6,1.92,Vector3(1.68,.22,.52),stone_dark)
                if (row+col)%5==0: b.crystal(_pos(x+1.6,z),.7,Color("#a4b9f1"))
        for z in range(-145,-27,9):
            _box(float(side)*101,z,1.0,Vector3(.6,2,7.8),stone_dark,true)
    for x in [-11,11]:
        _box(x,-30,2.2,Vector3(2,4.4,2),stone,true)
        b.cylinder(_pos(x,-30,4.65),1.35,.8,stone_dark)
        _lantern(x,-53)
        _lantern(x,-125)

# Optional secret, hidden just beyond the eastern end of the original grave field.
# There is no map marker or progression requirement; the previous cemetery is untouched.
func _secret_cemetery() -> void:
    var cemetery_path: String = "res://assets/glb/CH3-Cimetiere-Hante-Secret-Anime.glb"
    var packed := load(cemetery_path) as PackedScene
    if packed == null:
        push_warning("Cimetière secret absent")
        return
    var secret := packed.instantiate() as Node3D
    secret.name = "CimetiereSecret"
    root.add_child(secret)
    secret.position = _pos(121.0, -174.0)
    # The GLB uses real metres and is already ground-aligned. Only solid masonry
    # and trees have collision: the open gateway and grass remain walkable.
    for child in secret.find_children("*", "MeshInstance3D", true, false):
        var mesh := child as MeshInstance3D
        if String(mesh.name).begins_with("Fixe_"):
            mesh.create_trimesh_collision()
        if String(mesh.name).begins_with("Flamme_"):
            var glow := OmniLight3D.new()
            glow.name = "LueurSpectrale"
            glow.light_color = Color("#58bcff")
            glow.light_energy = 0.8
            glow.omni_range = 4.0
            glow.shadow_enabled = false
            mesh.add_child(glow)
    var ap := preload("res://scripts/model_assets.gd").animation_player(secret)
    if ap != null:
        var clips := ap.get_animation_list()
        for clip in clips:
            if String(clip).contains("Cimetiere_Aura_Portail"):
                ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
                ap.play(clip)
                break
    # Around the main cemetery's south-east wall, a small bend is discoverable
    # by exploration. Dead trees and ruins conceal the entrance from the avenue.
    for p in [Vector2(92,-144),Vector2(98,-149),Vector2(104,-152),Vector2(111,-153),Vector2(117,-154),Vector2(121,-155)]:
        _box(p.x,p.y,.035,Vector3(3.2,.07,3.8),ground,false)
    for p in [Vector2(105,-143),Vector2(110,-145),Vector2(114,-148),Vector2(128,-148),Vector2(134,-148),Vector2(140,-151),Vector2(104,-162),Vector2(102,-180)]:
        _tree(p.x,p.y,7.5+rng.randf()*3.0)
    for p in [Vector2(108,-146),Vector2(112,-149),Vector2(130,-150),Vector2(137,-150)]:
        _box(p.x,p.y,.8,Vector3(2.2,1.6,1.0),stone_dark,true)
    # The reveal label is only visible once the player reaches the gateway.
    var title := Label3D.new()
    title.text = L10n.display("Cimetière hanté secret")
    title.font_size = 52
    title.pixel_size = .012
    title.outline_size = 9
    title.modulate = Color("#a1c9ff")
    title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    title.visibility_range_end = 10.0
    secret.add_child(title)
    title.position = Vector3(0, 3.8, 15.6)

func _castle() -> void:
    # Walkable courtyard, towers, a central open gate and open boss hall beyond it.
    for x in [-35,35]:
        _box(x,-224,7,Vector3(2.5,14,92),stone,true)
        for z in [-180,-263]:
            var p:=_pos(x,z)
            b.cylinder(p+Vector3(0,11,0),6.2,22,stone_dark)
            b.barrier(p+Vector3(0,11,0),Vector3(10.5,22,10.5))
            b.cylinder(p+Vector3(0,24,0),7.3,6,roof,null,0.5)
        for z in range(-260,-178,6):
            _box(x,z,15.0,Vector3(3.0,2.0,3.2),stone_dark)
    for side in [-1,1]:
        var x:=float(side)*22.5
        _box(x,-180,7.0,Vector3(24.5,14,2.5),stone,true)
        _box(x,-270,7.0,Vector3(24.5,14,2.5),stone,true)
        _box(float(side)*18,-235,2.0,Vector3(2.0,4.0,2.0),stone_dark,true)
        _lantern(float(side)*11,-192)
        _lantern(float(side)*11,-250)
        for xx in range(13,34,6):
            _box(float(side)*xx,-180,14.9,Vector3(3,2,3),stone_dark)
    _box(0,-180,12.3,Vector3(21,3.0,2.5),stone,true)
    _box(0,-270,12.3,Vector3(21,3.0,2.5),stone,true)
    # Large courtyard arena, no interior wall blocking entry, boss or portal.
    for x in [-25,25]:
        _box(x,-229,5.2,Vector3(1.2,10.4,42),stone_dark,true)
    for x in [-17,17]:
        for z in [-208,-222,-236,-250]:
            _box(x,z,4.0,Vector3(2.2,8,2.2),stone,true)
            _box(x,z,8.15,Vector3(3.1,.4,3.1),stone_dark)
    # Roofed monumental hall, open at both ends, with high windows as dark recesses.
    _box(-25,-229,10.8,Vector3(1.7,.8,42),stone,true)
    _box(25,-229,10.8,Vector3(1.7,.8,42),stone,true)
    for side in [-1,1]:
        var slab:Node3D=_box(float(side)*13,-229,16.3,Vector3(28,.7,44),roof,false)
        slab.rotation.z=-float(side)*.36
        for z in range(-247,-209,9):
            _box(float(side)*24.1,z,6.8,Vector3(.32,4.5,2.4),light_mat)
    for x in [-8,8]:
        b.crystal(_pos(x,-247),2.3,Color("#889bff"))


func _distance_budget() -> void:
    # Culling is visual only, so static collision never disappears near the player.
    for n in root.find_children("*","MeshInstance3D",true,false):
        var mesh:=n as MeshInstance3D
        if mesh.mesh==null: continue
        var size:=mesh.get_aabb().size
        var longest:=maxf(size.x,maxf(size.y,size.z))
        if longest>200: continue
        mesh.visibility_range_end=75.0 if longest<3.0 else (120.0 if longest<10.0 else 210.0)
        mesh.visibility_range_end_margin=8.0

