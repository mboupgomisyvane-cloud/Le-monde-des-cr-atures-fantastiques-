extends Node3D
## Four autonomous enchanted motorcars and a separate drivable vehicle, chapter 4 only.
const PlayerVehicle = preload("res://scripts/player_vehicle.gd")
var player_car: CharacterBody3D
const SPEED := 7.0
const ROUTE := [Vector3(4,.10,126),Vector3(4,.10,-126),Vector3(38,.10,-126),Vector3(38,.10,126)]
var cars: Array[Dictionary]=[]
var total_length:=0.0
var lengths: Array[float]=[]
var shared: Dictionary={}

func _ready() -> void:
    name="Circulation de la cité"
    for i in range(ROUTE.size()):
        var length:float=ROUTE[i].distance_to(ROUTE[(i+1)%ROUTE.size()])
        lengths.append(length)
        total_length+=length
    for i in range(4):
        var car:=_make_car([Color("#ab3748"),Color("#216d9b"),Color("#2d8b77"),Color("#b69a48")][i],i)
        var distance:=28.0+total_length*i/4.0
        var pose:=_pose(distance)
        car.body.position=pose.origin
        car.body.basis=pose.basis
        car.distance=distance
        car.speed=SPEED
        cars.append(car)
    player_car=PlayerVehicle.new()
    var personal:=_make_car(Color("#7353bf"),4,player_car)
    player_car.position=Vector3(5.5,.10,226)
    player_car.configure(personal.wheels,personal.collision)

func _mat(key: String,c: Color,metal:=0.0,rough:=.55,glow:=0.0) -> StandardMaterial3D:
    if shared.has(key): return shared[key]
    var m:=StandardMaterial3D.new()
    m.albedo_color=c
    m.metallic=metal
    m.roughness=rough
    if glow>0:
        m.emission_enabled=true
        m.emission=c
        m.emission_energy_multiplier=glow
    shared[key]=m
    return m

func _mesh(parent: Node3D,mesh: Mesh,p: Vector3,mat: Material) -> MeshInstance3D:
    var instance:=MeshInstance3D.new()
    instance.mesh=mesh
    instance.material_override=mat
    instance.position=p
    parent.add_child(instance)
    return instance

func _box(parent: Node3D,p: Vector3,size: Vector3,mat: Material) -> MeshInstance3D:
    var m:=BoxMesh.new()
    m.size=size
    return _mesh(parent,m,p,mat)

# Four cross-sections, chamfered and tapered, connect to make a proper car silhouette.
# Contact points and cabin glass are distinct surfaces rather than a single cuboid.
func _hull(parent: Node3D,sections: Array,mat: Material) -> void:
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rings:Array=[]
    for section in sections:
        var z:float=section[0]
        var w:float=section[1]
        var bottom:float=section[2]
        var top:float=section[3]
        var cut:=minf(.13,(top-bottom)*.24)
        rings.append([Vector3(-w+cut,bottom,z),Vector3(w-cut,bottom,z),Vector3(w,bottom+cut,z),Vector3(w,top-cut,z),Vector3(w-cut,top,z),Vector3(-w+cut,top,z),Vector3(-w,top-cut,z),Vector3(-w,bottom+cut,z)])
    for i in range(rings.size()-1):
        for j in range(8):
            var k: int=(j+1)%8
            for v in [rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][j],rings[i+1][k],rings[i][k]]: st.add_vertex(v)
    for j in range(1,7):
        for v in [rings[0][0],rings[0][j],rings[0][j+1],rings[-1][0],rings[-1][j+1],rings[-1][j]]: st.add_vertex(v)
    st.generate_normals()
    _mesh(parent,st.commit(),Vector3.ZERO,mat)

func _make_car(color: Color,index: int,custom_body: CharacterBody3D=null) -> Dictionary:
    var body: PhysicsBody3D=custom_body if custom_body!=null else AnimatableBody3D.new()
    if custom_body==null:
        body.name="Voiture magique %d"%(index+1)
        body.add_to_group("city_cars")
        body.sync_to_physics=false
    else:
        body.name="Voiture du joueur"
        body.add_to_group("player_city_vehicle")
    add_child(body)
    var paint:=_mat("paint"+str(index),color,.55,.31)
    # Winding-independent panels on the custom section mesh.
    paint.cull_mode=BaseMaterial3D.CULL_DISABLED
    var glass:=_mat("glass",Color("#203748"),.65,.18)
    glass.cull_mode=BaseMaterial3D.CULL_DISABLED
    if custom_body!=null:
        glass=glass.duplicate() as StandardMaterial3D
        glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        glass.albedo_color=Color(.20,.36,.45,.28)
        glass.roughness=.20
    var gold:=_mat("gold",Color("#e1ba76"),.78,.27)
    var rubber:=_mat("rubber",Color("#1b2029"),0,.87)
    var steel:=_mat("chrome",Color("#b7c8ce"),.85,.27)
    var front:=_mat("front_glow",Color("#b9edff"),.1,.3,1.8)
    var rear:=_mat("rear_glow",Color("#ff3e47"),.1,.3,1.3)
    _hull(body,[[-2.15,.82,.39,.86],[-1.85,1.0,.38,1.00],[-.65,1.02,.37,1.13],[1.35,1.02,.37,1.08],[1.95,.90,.42,.90],[2.12,.76,.44,.80]],paint)
    _hull(body,[[-1.16,.83,.94,1.06],[-.58,.72,1.05,1.76],[.52,.72,1.05,1.76],[1.30,.84,.96,1.08]],glass)
    _hull(body,[[-.63,.70,1.70,1.78],[.56,.70,1.70,1.78]],paint)
    for side in [-1,1]:
        _box(body,Vector3(side*.99,.70,0),Vector3(.06,.13,2.1),gold)
        _box(body,Vector3(side*.79,1.39,-.08),Vector3(.055,.54,.10),paint)
        _box(body,Vector3(side*1.04,1.05,-.56),Vector3(.20,.15,.13),gold)
        _box(body,Vector3(side*.63,.74,-2.14),Vector3(.46,.19,.075),front)
        _box(body,Vector3(side*.61,.73,2.13),Vector3(.42,.18,.075),rear)
        _box(body,Vector3(side*1.04,.99,-.75),Vector3(.05,.07,.29),steel)
    _box(body,Vector3(0,.66,-2.16),Vector3(.62,.27,.078),rubber)
    for x in [-.20,-.10,.0,.10,.20]: _box(body,Vector3(x,.66,-2.21),Vector3(.035,.22,.025),gold)
    for z in [-2.04,2.04]: _box(body,Vector3(0,.43,z),Vector3(1.69,.13,.21),steel)
    var crystal:=PrismMesh.new()
    crystal.size=Vector3(.25,.33,.2)
    _mesh(body,crystal,Vector3(0,1.05,-1.96),front)
    if custom_body!=null:
        # Cabin contains a real seat and steering wheel; all autonomous cars retain their existing models.
        _box(body,Vector3(-.36,.87,.27),Vector3(.51,.11,.44),rubber)
        _box(body,Vector3(-.36,1.12,.51),Vector3(.51,.50,.10),rubber)
        var column:=CylinderMesh.new()
        column.top_radius=.034
        column.bottom_radius=.034
        column.height=.23
        _mesh(body,column,Vector3(-.36,1.26,-.22),steel).rotation.x=deg_to_rad(58)
        var wheel_pivot:=Node3D.new()
        wheel_pivot.position=Vector3(-.36,1.36,-.07)
        wheel_pivot.rotation.x=deg_to_rad(62)
        body.add_child(wheel_pivot)
        var wheel_ring:=TorusMesh.new()
        wheel_ring.inner_radius=.13
        wheel_ring.outer_radius=.18
        wheel_ring.rings=18
        wheel_ring.ring_segments=8
        var wheel_hub:=Node3D.new()
        wheel_pivot.add_child(wheel_hub)
        _mesh(wheel_hub,wheel_ring,Vector3.ZERO,rubber)
        _box(wheel_hub,Vector3.ZERO,Vector3(.29,.035,.038),steel)
        _box(wheel_hub,Vector3(0,0,.07),Vector3(.04,.035,.15),steel)
        body.set_meta("steering_visual",wheel_hub)
        for hand in ["L","R"]:
            var grip:=Marker3D.new()
            grip.name="Grip_"+hand
            grip.position=Vector3(-.15 if hand=="L" else .15,0,0)
            wheel_hub.add_child(grip)
            body.set_meta("hand_target_"+hand,grip)
    var wheels:Array[Node3D]=[]
    var tire:=CylinderMesh.new()
    tire.top_radius=.42
    tire.bottom_radius=.42
    tire.height=.27
    tire.radial_segments=18
    tire.rings=2
    var rim:=CylinderMesh.new()
    rim.top_radius=.26
    rim.bottom_radius=.26
    rim.height=.29
    rim.radial_segments=12
    for x in [-1,1]:
        for z in [-1.34,1.34]:
            var wheel:=Node3D.new()
            wheel.position=Vector3(x*.92,.42,z)
            body.add_child(wheel)
            _mesh(wheel,tire,Vector3.ZERO,rubber).rotation.z=PI/2
            _mesh(wheel,rim,Vector3(x*.015,0,0),steel).rotation.z=PI/2
            for a in range(5):
                var spoke:=_box(wheel,Vector3(x*.17,0,0),Vector3(.03,.46,.07),gold)
                spoke.rotation.x=a*TAU/5.0
            wheels.append(wheel)
    var collision:=CollisionShape3D.new()
    var shape:=BoxShape3D.new()
    shape.size=Vector3(2.07,1.60,4.30)
    collision.shape=shape
    collision.position.y=.83
    body.add_child(collision)
    return {"body":body,"wheels":wheels,"collision":collision,"distance":0.0,"speed":0.0}

func _pose(distance: float) -> Transform3D:
    var d:=fposmod(distance,total_length)
    for i in range(lengths.size()):
        if d<=lengths[i] or i==lengths.size()-1:
            var a:Vector3=ROUTE[i]
            var b:Vector3=ROUTE[(i+1)%ROUTE.size()]
            var direction:Vector3=(b-a).normalized()
            return Transform3D(Basis.looking_at(direction),a+direction*d)
        d-=lengths[i]
    return Transform3D.IDENTITY

func _physics_process(delta: float) -> void:
    var game:=get_tree().current_scene
    var hero:Node3D
    if game!=null and "player" in game: hero=game.player
    for i in range(cars.size()):
        var car:=cars[i]
        var body:AnimatableBody3D=car.body
        var halt:=false
        if is_instance_valid(hero):
            var diff:=body.to_local(hero.global_position)
            # Yield before contact when the hero crosses or stands in this lane.
            halt=absf(diff.x)<2.9 and absf(diff.z)<8.6 and absf(diff.y)<3.0
        if is_instance_valid(player_car):
            var car_diff:=body.to_local(player_car.global_position)
            if absf(car_diff.x)<3.0 and car_diff.z>-12.0 and car_diff.z<3.7 and absf(car_diff.y)<2.5: halt=true
        for j in range(cars.size()):
            if i==j: continue
            var gap:=fposmod(float(cars[j].distance)-float(car.distance),total_length)
            if gap<11.0: halt=true
        car.speed=move_toward(float(car.speed),0.0 if halt else SPEED,delta*(18.0 if halt else 4.5))
        car.distance=fposmod(float(car.distance)+float(car.speed)*delta,total_length)
        var pose:=_pose(car.distance)
        body.position=pose.origin
        body.quaternion=body.quaternion.slerp(pose.basis.get_rotation_quaternion(),minf(1.0,delta*8.0))
        for wheel in car.wheels: wheel.rotate_x(float(car.speed)*delta/.42)
