extends RefCounted
# Compact instanced architectural kit. Only structural volumes use physics shapes.
var b
var batches: Dictionary={}
var stone: Material
var gold: Material
var trim: Material
var roof: Material
var glass: Material
var road: Material
var violet: Material
var teal: Material
var fountain_light: OmniLight3D

func build(builder) -> void:
    b=builder
    b._terrain(144,260,4)
    stone=b.color_mat("city_stone",Color("#b7b3b0"))
    gold=b.color_mat("city_gold",Color("#cba361"))
    trim=b.color_mat("city_trim",Color("#e6d9c0"))
    roof=b.color_mat("city_roof",Color("#28465a"))
    glass=b.color_mat("city_glass",Color("#73dff2"),.8)
    var paving_shader:=Shader.new()
    paving_shader.code="""shader_type spatial;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
vec2 p=wp.xz*1.25; p.x+=mod(floor(p.y),2.0)*.5;
vec2 f=fract(p); float seam=smoothstep(.015,.065,min(min(f.x,1.-f.x),min(f.y,1.-f.y)));
float tone=hash(floor(p)); ALBEDO=mix(vec3(.25,.28,.32),vec3(.39,.43,.48)*(0.86+tone*.25),seam); ROUGHNESS=.89;
}
"""
    var paving:=ShaderMaterial.new()
    paving.shader=paving_shader
    road=paving
    violet=b.color_mat("city_violet",Color("#856cb8"),.32)
    teal=b.color_mat("city_teal",Color("#246e82"))
    _paving(Vector3(0,.035,0),Vector3(18,.07,510))
    _paving(Vector3(0,.045,177),Vector3(110,.09,78))
    for z in [126,44,-34,-126]:
        _paving(Vector3(0,.045,z),Vector3(266,.09,15))
    for x in [-82,-38,38,82]:
        _paving(Vector3(x,.025,5),Vector3(10,.05,382))
    # District buildings flank rather than obstruct the through-streets.
    for z in [99,73,18,-8,-60,-96]:
        for x in [-119,-98,-59,-21,21,59,98,119]:
            var p:=Vector3(x,0,z)
            if b._near_reserved(p,15): continue
            if z>=73:
                _house(p,12,16,6.6+b.rng.randf()*3.2,true,x<0)
            elif z>=-8:
                _house(p,12,16,8.0+b.rng.randf()*4.0,false,x<0)
            else:
                _tower(p,4.6,15.0+b.rng.randf()*11.0,teal if x<0 else violet)
    # Smaller shops face the open market plaza; lanes stay free.
    for p in [Vector3(-70,0,111),Vector3(-53,0,111),Vector3(53,0,111),Vector3(70,0,111),Vector3(-70,0,58),Vector3(70,0,58)]:
        if not b._near_reserved(p,8): _stall(p)
    _open_shop(Vector3(-104,0,120),true)
    _open_shop(Vector3(104,0,120),false)
    for z in range(-143,223,22):
        for x in [-10,10]:
            if not b._near_reserved(Vector3(x,0,z),5): _lamp(Vector3(x,0,z))
    for x in [-48,48]:
        for z in [145,205]:
            _planter(Vector3(x,0,z))
    _fountain(Vector3(0,0,172))
    _castle()
    for data in [["PLACE CENTRALE",-25,211],["QUARTIER COMMERÇANT",-11,118],["QUARTIER RÉSIDENTIEL",11,37],["QUARTIER DES TOURS",-11,-43],["CHÂTEAU",11,-135]]:
        _sign(Vector3(data[1],0,data[2]),data[0])
    _interactive(Vector3(0,0,187),"Fontaine magique","L’eau de la fontaine s’illumine. Les quartiers sont accessibles par les rues.")
    _interactive(Vector3(-48,0,120),"Marché","Les étals du marché ; les plans disparus peuvent se cacher dans les quartiers.")
    _interactive(Vector3(38,0,43),"Quartier résidentiel","Les maisons fantastiques bordent les ruelles.")
    _interactive(Vector3(38,0,-66),"Cristal des tours","Le cristal diffuse une lumière magique.")
    _interactive(Vector3(11,0,-152),"Entrée du château","Libère les cinq animaux avant le combat du château.")
    _flush()
    b.world.add_child(preload("res://scripts/city_traffic.gd").new())

func _batch(p: Vector3,size: Vector3,mat: Material,rot:=0.0) -> void:
    if not batches.has(mat): batches[mat]=[]
    var basis:=Basis(Vector3.UP,rot)*Basis.from_scale(size)
    batches[mat].append(Transform3D(basis,p))

func _flush() -> void:
    for mat in batches:
        var mesh:=BoxMesh.new()
        mesh.material=mat
        var mm:=MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.mesh=mesh
        mm.instance_count=batches[mat].size()
        for i in range(mm.instance_count): mm.set_instance_transform(i,batches[mat][i])
        var n:=MultiMeshInstance3D.new()
        n.multimesh=mm
        n.name="ArchitectureInstanciee"
        b.world.add_child(n)

func _paving(p: Vector3,s: Vector3) -> void:
    _batch(p,s,road)
    if s.x<s.z:
        for x in [-1,1]:
            _batch(p+Vector3(x*(s.x*.5-.3),.055,0),Vector3(.32,.08,s.z),trim)
        for z in range(int(-s.z/2),int(s.z/2),8):
            _batch(p+Vector3(0,.057,z),Vector3(.15,.06,2.4),gold)
    else:
        for z in [-1,1]:
            _batch(p+Vector3(0,.055,z*(s.z*.5-.3)),Vector3(s.x,.08,.32),trim)

func _house(p: Vector3,w: float,d: float,h: float,shop: bool,left: bool) -> void:
    var wall: Material=b.color_mat("facade"+str(int(p.x+p.z)%4),[Color("#d1bfa5"),Color("#c6d1d6"),Color("#b7a3a0"),Color("#b4b2d0")][posmod(int(p.x+p.z),4)])
    _batch(p+Vector3(0,h/2,0),Vector3(w,h,d),wall)
    b.barrier(p+Vector3(0,h/2,0),Vector3(w,h,d))
    _batch(p+Vector3(0,.25,0),Vector3(w+.6,.5,d+.6),stone)
    _batch(p+Vector3(0,h-.3,0),Vector3(w+.75,.6,d+.75),trim)
    _batch(p+Vector3(0,h/2,0),Vector3(w+.2,.22,d+.22),gold)
    for z in [-1,1]:
        var zf: float=z*(d/2+.06)
        for x in [-1,1]:
            _batch(p+Vector3(x*(w/2-.4),h/2,zf),Vector3(.48,h,.35),trim)
            for y in [2.8,h-1.6]:
                if y>h: continue
                _batch(p+Vector3(x*w*.25,y,zf),Vector3(2.1,2.6,.18),gold)
                _batch(p+Vector3(x*w*.25,y,zf+z*.10),Vector3(1.65,2.15,.12),glass)
                _batch(p+Vector3(x*w*.25,y,zf+z*.20),Vector3(.11,2.1,.10),trim)
                _batch(p+Vector3(x*w*.25,y,zf+z*.20),Vector3(1.65,.12,.10),trim)
    # Distinct doorway facing the boulevard.
    var sign_x: float=1 if left else -1
    var xface: float=sign_x*(w/2+.09)
    _batch(p+Vector3(xface,1.9,0),Vector3(.24,3.8,2.6),gold)
    _batch(p+Vector3(xface+sign_x*.13,1.8,0),Vector3(.17,3.35,2.0),roof)
    if shop:
        _batch(p+Vector3(sign_x*(w/2+1.3),3.7,0),Vector3(3.0,.22,6.0),teal)
        for z in [-2.7,2.7]: _batch(p+Vector3(sign_x*(w/2+2.6),1.85,z),Vector3(.16,3.7,.16),gold)
    var r: MeshInstance3D=b.cylinder(p+Vector3(0,h+2.1,0),w*.82,4.2,roof,null,0.0)
    r.rotation.y=PI/4
    r.scale.z=d/w
    b.crystal(p+Vector3(0,h+4.0,0),.7,Color("#8df4ff"))

func _tower(p: Vector3,r: float,h: float,accent: Material) -> void:
    b.cylinder(p+Vector3(0,h/2,0),r,h,stone)
    b.barrier(p+Vector3(0,h/2,0),Vector3(r*1.65,h,r*1.65))
    for y in [1.0,h*.40,h*.72,h-.65]:
        b.cylinder(p+Vector3(0,y,0),r*1.07,.6,gold)
    for a in range(8):
        var angle: float=a*TAU/8
        var q:=Vector3(sin(angle),0,cos(angle))*r*.93
        _batch(p+q+Vector3(0,h*.59,0),Vector3(.75,h*.32,.24),glass,angle)
    b.cylinder(p+Vector3(0,h+3.1,0),r*1.23,6.2,accent,null,.20)
    b.crystal(p+Vector3(0,h+6.0,0),2.1,Color("#85d9ff"))
    b.cylinder(p+Vector3(0,.35,0),r*1.25,.7,trim)

func _open_shop(p: Vector3,left: bool) -> void:
    var direction: float=1.0 if left else -1.0
    var w:=12.0
    var d:=12.0
    for z in [-6,6]:
        _batch(p+Vector3(0,2.5,z),Vector3(w,5,.65),stone)
        b.barrier(p+Vector3(0,2.5,z),Vector3(w,5,.65))
    _batch(p+Vector3(-direction*5.7,2.5,0),Vector3(.65,5,d),stone)
    b.barrier(p+Vector3(-direction*5.7,2.5,0),Vector3(.65,5,d))
    _batch(p+Vector3(0,5.25,0),Vector3(w+1,.7,d+1),roof)
    _batch(p+Vector3(direction*4.5,4.6,0),Vector3(3.5,.4,d+1),teal)
    for z in [-5,5]:
        _batch(p+Vector3(direction*5.7,2.4,z),Vector3(.65,4.8,.65),gold)
    # Enter the shop through its open front, with a counter on the back wall.
    _batch(p+Vector3(-direction*3.0,.8,0),Vector3(2,1.6,8),trim)
    b.barrier(p+Vector3(-direction*3.0,.8,0),Vector3(2,1.6,8))
    for z in [-3,0,3]: b.crystal(p+Vector3(-direction*3.0,1.7,z),.7,Color("#9be6f5"))
    _interactive(p+Vector3(direction*1.0,0,0),"Boutique magique","Une boutique ouverte sur le marché. Des cristaux magiques sont exposés.")
    
func _stall(p: Vector3) -> void:
    _batch(p+Vector3(0,.8,0),Vector3(6,1.6,3),stone)
    b.barrier(p+Vector3(0,.85,0),Vector3(6,1.7,3))
    _batch(p+Vector3(0,1.65,0),Vector3(6.5,.25,3.5),gold)
    for x in [-3,3]:
        for z in [-1.6,1.6]: _batch(p+Vector3(x,2.5,z),Vector3(.18,5,.18),roof)
    for i in range(7):
        _batch(p+Vector3((i-3)*.95,4.95,0),Vector3(.95,.19,4.2),teal if i%2==0 else trim)
    for i in range(3): b.crystal(p+Vector3(i*1.2-1.2,1.8,0),.48,Color("#f4ca89"))

func _lamp(p: Vector3) -> void:
    _batch(p+Vector3(0,1.65,0),Vector3(.23,3.3,.23),roof)
    _batch(p+Vector3(0,.25,0),Vector3(.65,.5,.65),stone)
    _batch(p+Vector3(0,3.3,0),Vector3(.65,.24,.65),gold)
    b.crystal(p+Vector3(0,3.3,0),.8,Color("#8bdbff"))

func _planter(p: Vector3) -> void:
    b.cylinder(p+Vector3(0,.35,0),1.7,.7,stone)
    b.cylinder(p+Vector3(0,.8,0),1.3,.2,teal)
    for a in range(5): b.crystal(p+Vector3(cos(a*TAU/5)*.8,.85,sin(a*TAU/5)*.8),.9,Color("#9be6c7"))

func _fountain(p: Vector3) -> void:
    b.cylinder(p+Vector3(0,.35,0),7.0,.7,stone)
    b.cylinder(p+Vector3(0,.75,0),6.7,.12,b.color_mat("city_water",Color("#3198c6"),.45))
    var rim:=TorusMesh.new()
    rim.inner_radius=6.35
    rim.outer_radius=7.1
    var r:=MeshInstance3D.new()
    r.mesh=rim
    r.material_override=trim
    r.position=p+Vector3(0,.78,0)
    b.world.add_child(r)
    b.cylinder(p+Vector3(0,1.8,0),1.05,3.6,gold)
    b.cylinder(p+Vector3(0,3.65,0),2.7,.4,trim)
    b.crystal(p+Vector3(0,3.9,0),2.6,Color("#85eaff"))
    fountain_light=OmniLight3D.new()
    fountain_light.position=p+Vector3(0,4.4,0)
    fountain_light.light_color=Color("#67e6ff")
    fountain_light.omni_range=19
    fountain_light.light_energy=2.3
    fountain_light.shadow_enabled=false
    b.world.add_child(fountain_light)
    # Low-cost animated magic droplets: looping trajectories, no per-frame mesh creation.
    var water: Material=b.color_mat("city_drops",Color("#6af2ff"),1.1)
    for i in range(16):
        var a:=i*TAU/16
        var drop: MeshInstance3D=b.cylinder(p+Vector3(0,4.0,0),.13,.34,water)
        var end:=p+Vector3(cos(a)*5.7,.95,sin(a)*5.7)
        var tw:=drop.create_tween().set_loops()
        tw.tween_property(drop,"position",p+Vector3(cos(a)*2.1,5.1,sin(a)*2.1),.65).set_trans(Tween.TRANS_SINE)
        tw.tween_property(drop,"position",end,1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        tw.tween_property(drop,"position",p+Vector3(0,4.0,0),0)
        tw.tween_interval(i*.034)
    # Player can walk around the basin; the central pedestal remains solid.
    var basin:=StaticBody3D.new()
    var shape:=CollisionShape3D.new()
    var cylinder_shape:=CylinderShape3D.new()
    cylinder_shape.radius=6.9
    cylinder_shape.height=1.6
    shape.shape=cylinder_shape
    basin.position=p+Vector3(0,.8,0)
    basin.add_child(shape)
    b.world.add_child(basin)

func _castle() -> void:
    var cz:=-198.0
    var wall_h:=13.0
    for x in [-38,38]:
        _batch(Vector3(x,wall_h/2,-165),Vector3(52,wall_h,5),stone)
        b.barrier(Vector3(x,wall_h/2,-165),Vector3(52,wall_h,5))
        _batch(Vector3(x,wall_h-.4,-165),Vector3(52.6,.7,5.6),trim)
        for xx in range(-24,25,6): _batch(Vector3(x+xx,wall_h+1,-165),Vector3(3.3,2,5.3),stone)
        _tower(Vector3(x*1.65,0,-166),6.0,19.5,violet)
        _tower(Vector3(x*1.65,0,-238),6.0,23.5,violet)
        _batch(Vector3(x*1.65,6,cz),Vector3(5,12,65),stone)
        b.barrier(Vector3(x*1.65,6,cz),Vector3(5,12,65))
    # Open entrance under gilded lintel; no invisible collision in the arch.
    for x in [-10,10]:
        _batch(Vector3(x,7,-165),Vector3(4,14,7),trim)
        b.barrier(Vector3(x,7,-165),Vector3(4,14,7))
        _tower(Vector3(x*2.15,0,-238),5.5,26.0,roof)
    _batch(Vector3(0,12.7,-165),Vector3(18,3.0,5.5),gold)
    b.barrier(Vector3(0,12.7,-165),Vector3(18,3,5.5))
    _paving(Vector3(0,.06,-211),Vector3(90,.12,85))
    for p in [Vector3(-30,0,-201),Vector3(30,0,-201),Vector3(-30,0,-225),Vector3(30,0,-225)]:
        b.cylinder(p+Vector3(0,.45,0),2.2,.9,stone)
        b.crystal(p+Vector3(0,.9,0),3.7,Color("#aa9cff"))
    # Rear colonnade leaves the real portal and its approach unobstructed.
    for x in [-42,-30,-18,18,30,42]:
        _batch(Vector3(x,7,-251),Vector3(3,14,3),trim)
        b.barrier(Vector3(x,7,-251),Vector3(3,14,3))
        _batch(Vector3(x,14,-251),Vector3(5,.7,5),gold)
    _batch(Vector3(0,15,-251),Vector3(92,2.0,5.0),stone)

func _sign(p: Vector3,title: String) -> void:
    _batch(p+Vector3(0,1.6,0),Vector3(.24,3.2,.24),roof)
    _batch(p+Vector3(0,3.15,0),Vector3(7,.85,.25),roof)
    var l:=Label3D.new()
    l.text=L10n.display(title)
    l.font_size=40
    l.pixel_size=.012
    l.outline_size=8
    l.modulate=Color("#fff0bd")
    l.position=p+Vector3(0,3.15,.20)
    l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    l.visibility_range_end=65
    b.world.add_child(l)

func _interactive(p: Vector3,title: String,description: String) -> void:
    var n:=Node3D.new()
    n.name=title
    n.position=p
    n.set_meta("kind","city_object")
    n.set_meta("hint","Examiner : "+title)
    n.set_meta("description",description)
    if title=="Fontaine magique": n.set_meta("magic_light",fountain_light)
    b.world.add_child(n)
    n.add_to_group("interactables")
    var label:=Label3D.new()
    label.text=L10n.display("◇ "+title)
    label.position.y=1.6
    label.font_size=34
    label.modulate=Color("#e3d4ff")
    label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
    label.visibility_range_end=24
    n.add_child(label)

