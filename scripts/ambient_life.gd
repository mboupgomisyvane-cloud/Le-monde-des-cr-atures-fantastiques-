extends RefCounted
# Optional, autonomous ecosystem. No quests, combat, compass markers or saved progress.
const Catalog=preload("res://scripts/ambient_catalog.gd")
const Models=preload("res://scripts/model_assets.gd")
const Plants=preload("res://scripts/ambient_plants.gd")
const PEOPLE_LIMIT:=6
const ANIMAL_LIMIT:=24
const ACTIVE_RANGE:=66.0
const RETAIN_RANGE:=77.0
var builder
var root: Node3D
var plants: RefCounted
var records: Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var refresh:=0.0
var clock:=0.0

func build(b) -> void:
    builder=b
    rng.seed=613727+b.chapter*123
    root=Node3D.new()
    root.name="Vie autonome"
    b.world.add_child(root)
    root.tree_exiting.connect(_release)
    if b.chapter==7:
        # Keep every traveller on the passenger island. The five rescues are the only fauna.
        var points:=[Vector2(-7,129),Vector2(7,105),Vector2(-6,73),Vector2(7,48),Vector2(-7,3),Vector2(6,-41),Vector2(-5,-71),Vector2(8,-103)]
        var roles:=["Guichetier","Voyageuse","Écolier","Porteur","Mécanicienne","Marchand","Cheminot","Voyageuse"]
        for i in range(points.size()):
            var row:Array=Catalog.PEOPLE[[3,3,3,4,4,4,1,1][i]][i%3]
            var point:Vector2=points[i]
            _record(row[0],roles[i],row[2],"human","ground",.96,2.4,Vector3(point.x,.025,point.y),row[3],i)
        # Two modular travellers stay on the same safe island.
        for i in range(Catalog.MODULAR[6].size()):
            var x: float = -7.0 if i==0 else 7.0
            var z: float = 86.0 if i==0 else -22.0
            _record(Catalog.MODULAR_ROOT+Catalog.MODULAR[6][i],roles[i+4],1.70,"human","ground",.96,2.4,Vector3(x,.025,z),"interact",i+8)
        return
    var index: int=b.chapter-1
    plants=Plants.new()
    plants.build(b,Catalog.PLANTS[index],Catalog.ZONES[index])
    plants.builder=null
    var zones: Array=Catalog.ZONES[index]
    for zi in range(zones.size()):
        var z: float=zones[zi]
        var people: Array=Catalog.PEOPLE[index]
        # Three-person groups along the route, but the haunted chapter stays mysterious.
        if (b.chapter!=3 or zi%2==0) and (b.chapter!=1 or zi<6):
            for i in range(people.size()):
                var row: Array=people[i]
                var side: float=-1.0 if zi%2==0 else 1.0
                var pos:=_home(z,side,i,true,"ground")
                _record(row[0],row[1],row[2],"human","bridge" if b.chapter==2 else "ground",.93,3.8,pos,row[3],zi+i)
            # Extra modular villagers, keeping every original resident present.
            var modular: Array=Catalog.MODULAR[index]
            var modular_index: int=(floori(float(zi)/2.0) if b.chapter==3 else zi)%modular.size()
            var extra_side: float=-1.0 if zi%2==0 else 1.0
            var extra_pos:=_home(z,extra_side,people.size(),true,"ground")
            var extra_role: String=people[modular_index%people.size()][1]
            _record(Catalog.MODULAR_ROOT+modular[modular_index],extra_role,1.66+.06*float(zi%3),"human","bridge" if b.chapter==2 else "ground",.93,3.8,extra_pos,"interact",zi+b.chapter*5)
        var animals: Array=Catalog.FAUNA[index]
        for i in range(animals.size()*2):
            var row: Array=animals[i%animals.size()]
            var side: float=-1.0 if i%2==0 else 1.0
            var pos:=_home(z,side,i,false,row[3])
            _record(row[0],row[1],row[2],"fauna",row[3],row[4],row[5],pos,"special",zi+i)

func _release() -> void:
    # Break the builder/life reference cycle when a chapter is replaced.
    records.clear()
    builder=null

func _home(z: float, side: float, slot: int, human: bool, habitat: String) -> Vector3:
    var zz:=z+(float(slot)-1.0)*2.1 if human else z+rng.randf_range(-11,11)
    var xx:=side*rng.randf_range(8.0,15.0)
    match builder.chapter:
        1: xx=builder.path_x(zz)+side*rng.randf_range(7.5,15.0)
        2: xx=side*(rng.randf_range(2.2,3.8) if human else rng.randf_range(9.6,18.0))
        3: xx=side*rng.randf_range(9.0,15.5)
        4: xx=side*rng.randf_range(10.3,12.4)
        5: xx=side*rng.randf_range(9.0,17.0)
    var pos:=Vector3(xx,0,zz)
    for i in range(6):
        if not builder._near_reserved(pos,5.3 if human else 3.8): break
        pos.z+=4.5
    return _height(pos,"bridge" if human and builder.chapter==2 else habitat)

func _height(p: Vector3, habitat: String) -> Vector3:
    if habitat=="bridge":
        p.x=clampf(p.x,-3.9,3.9)
        p.y=5.04
    elif habitat=="water":
        p.x=signf(p.x)*clampf(absf(p.x),9.2,45.0)
        p.y=.23
    else:
        p.y=builder.height_at(p.x,p.z)+.025
        if habitat=="fly": p.y+=1.15
        if habitat=="fly_high": p.y+=3.8
    return p

func _record(file: String, role: String, h: float, kind: String, habitat: String, speed: float, radius: float, pos: Vector3, action: String, variant: int) -> void:
    records.append({"file":file if file.begins_with("res://") else Catalog.ROOT+file,"role":role,"height":h,"kind":kind,"habitat":habitat,"speed":speed,"radius":radius,"home":pos,"pos":pos,"target":pos,"action":action,"variant":variant,"node":null,"anim":null,"state":"rest","wait":rng.randf_range(.8,2.7),"greet":0.0,"blocked":0.0,"phase":rng.randf_range(0,TAU),"retry":0.0})

func _distance(a: Vector3,b: Vector3) -> float:
    return Vector2(a.x-b.x,a.z-b.z).length()

func _space_clear(p: Vector3, human: bool, exclude: Array[RID]=[]) -> bool:
    var q:=PhysicsShapeQueryParameters3D.new()
    var shape:=SphereShape3D.new()
    shape.radius=.29 if human else .12
    q.shape=shape
    q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(.83 if human else .28))
    q.collision_mask=1
    q.exclude=exclude
    q.collide_with_areas=false
    return root.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func _instantiate(r: Dictionary, hero: Vector3) -> bool:
    var human: bool=r.kind=="human"
    var p: Vector3=r.pos
    var found:=false
    for attempt in range(12):
        if _distance(p,hero)>1.8 and not builder._near_reserved(p,4.0 if human else 2.5) and _space_clear(p,human):
            found=true
            break
        var home: Vector3=r.home
        p=_height(home+Vector3(rng.randf_range(-3.2,3.2),0,rng.randf_range(-5,5)),r.habitat)
    if not found: return false
    var node: Node3D
    if human:
        var body:=CharacterBody3D.new()
        body.collision_layer=1
        body.collision_mask=1
        body.floor_snap_length=.38
        var cs:=CollisionShape3D.new()
        var capsule:=CapsuleShape3D.new()
        capsule.radius=.27
        capsule.height=float(r.height)*.92
        cs.shape=capsule
        cs.position.y=capsule.height*.5
        body.add_child(cs)
        node=body
    else:
        node=Node3D.new()
    node.name=r.role
    root.add_child(node)
    node.position=p
    node.rotation.y=rng.randf_range(0,TAU)
    var model:=Models.attach(node,r.file,r.height)
    if model==null:
        node.queue_free()
        return false
    node.set_meta("source_glb",r.file)
    node.set_meta("ambient_kind",r.kind)
    node.set_meta("habitat",r.habitat)
    node.add_to_group("ambient_people" if human else "ambient_fauna")
    var ap:=Models.animation_player(model)
    if ap!=null:
        for clip in ap.get_animation_list():
            if clip!="RESET": ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
        Models.play_preferred(ap,["idle","repos"])
        ap.seek(rng.randf_range(0,.7),true)
    if human:
        _variation(model,r.variant)
    else:
        # Keep tiny insects inexpensive even near dense vegetation.
        for mesh in model.find_children("*","MeshInstance3D",true,false):
            mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    r.node=node
    r.anim=ap
    r.pos=p
    r.target=p
    r.wait=rng.randf_range(.3,1.8)
    r.state="rest"
    return true

func _variation(model: Node3D, variant: int) -> void:
    var palette: Array[Color]=[Color.WHITE,Color("#d5e0bb"),Color("#e7c7b1"),Color("#b2ccdf"),Color("#98c9bc"),Color("#d9c39c"),Color("#b9a2c9"),Color("#b5c3a2")]
    for item in model.find_children("*","MeshInstance3D",true,false):
        var mesh:=item as MeshInstance3D
        var n:=String(mesh.name).to_lower()
        if n.contains("alternative") or n.contains("alternat"):
            mesh.visible=false
        if not (n.begins_with("clothing_") or n.contains("tunique") or n.contains("shirt") or n.contains("robe") or n.contains("gilet") or n.contains("pantalon") or n.contains("jupe") or n.contains("coat") or n.contains("veste")): continue
        if mesh.mesh==null: continue
        for i in range(mesh.mesh.get_surface_count()):
            var source:=mesh.get_active_material(i) as StandardMaterial3D
            if source==null: continue
            var mat:=source.duplicate() as StandardMaterial3D
            var color_index:=posmod(variant+(3 if n.contains("pants") or n.contains("pantalon") else 0),palette.size())
            mat.albedo_color*=palette[color_index]
            mesh.set_surface_override_material(i,mat)

func _unload(r: Dictionary) -> void:
    if is_instance_valid(r.node):
        r.node.queue_free()
    r.node=null
    r.anim=null
    r.retry=clock+.3

func _population(hero: Vector3) -> void:
    var near_people: Array[Dictionary]=[]
    var near_animals: Array[Dictionary]=[]
    var people_live:=0
    var animals_live:=0
    for r in records:
        var d:=_distance(r.home,hero)
        if is_instance_valid(r.node):
            if d>RETAIN_RANGE: _unload(r)
            elif r.kind=="human": people_live+=1
            else: animals_live+=1
        elif d<ACTIVE_RANGE and clock>=float(r.retry):
            if r.kind=="human": near_people.append(r)
            else: near_animals.append(r)
    near_people.sort_custom(func(a,b): return _distance(a.home,hero)<_distance(b.home,hero))
    near_animals.sort_custom(func(a,b): return _distance(a.home,hero)<_distance(b.home,hero))
    var added:=0
    for r in near_people:
        if people_live>=PEOPLE_LIMIT or added>=1: break
        if _instantiate(r,hero):
            added+=1
            people_live+=1
        else: r.retry=clock+2.0
    added=0
    for r in near_animals:
        if animals_live>=ANIMAL_LIMIT or added>=4: break
        if _instantiate(r,hero):
            added+=1
            animals_live+=1
        else: r.retry=clock+2.0

func _choose_target(r: Dictionary, hero: Vector3, flee: bool=false) -> Vector3:
    var home: Vector3=r.home
    var pos: Vector3=r.pos
    for i in range(8):
        var offset:=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1)).normalized()*rng.randf_range(1.0,r.radius)
        if flee and i<3:
            offset=(pos-hero).slide(Vector3.UP).normalized()*float(r.radius)
        var p:=_height(home+offset,r.habitat)
        if r.habitat=="bridge": p.x=signf(home.x)*clampf(absf(p.x),2.1,3.9)
        if not builder._near_reserved(p,4.0 if r.kind=="human" else 2.5):
            return p
    return pos

func _animate(r: Dictionary, names: Array) -> void:
    var ap: AnimationPlayer=r.anim
    if is_instance_valid(ap): Models.play_preferred(ap,names)

func _step(r: Dictionary, delta: float, hero: Vector3) -> void:
    var node: Node3D=r.node
    var human: bool=r.kind=="human"
    var pos:=node.position
    r.pos=pos
    var hero_distance:=_distance(pos,hero)
    r.wait=float(r.wait)-delta
    r.greet=maxf(0,float(r.greet)-delta)
    # Humans acknowledge the player occasionally; animals shy away rather than follow.
    if human and hero_distance<3.0 and float(r.greet)<=0.0:
        r.greet=14.0
        r.state="greet"
        r.wait=1.8
        _animate(r,["greet","wave","talk","interact","idle"])
    elif not human and hero_distance<1.6 and r.state!="flee" and float(r.greet)<=0:
        r.greet=5.0
        r.state="flee"
        r.target=_choose_target(r,hero,true)
        r.wait=3.0
        _animate(r,["react","move","run"])
    elif float(r.wait)<=0.0:
        if r.state=="walk" or r.state=="flee":
            r.state="rest"
            r.wait=rng.randf_range(1.5,4.6)
            _animate(r,[r.action,"idle"] if human else ["special","idle"])
        else:
            r.state="walk"
            r.target=_choose_target(r,hero)
            r.wait=rng.randf_range(3.0,8.0)
            _animate(r,["walk","move","run"] if human else ["move","walk","fly"])
    var dir:=Vector3.ZERO
    if r.state=="walk" or r.state=="flee":
        var target: Vector3=r.target
        dir=(target-pos).slide(Vector3.UP)
        if dir.length()<.24:
            r.wait=0.0
            dir=Vector3.ZERO
        else:
            dir=dir.normalized()
        if human and hero_distance<1.0:
            dir=Vector3.ZERO
            r.wait=0.0
    elif r.state=="greet":
        var look: Vector3=(hero-pos).slide(Vector3.UP)
        if look.length()>.1: node.rotation.y=lerp_angle(node.rotation.y,atan2(look.x,look.z),delta*4.0)
    if dir.length_squared()>.001:
        node.rotation.y=lerp_angle(node.rotation.y,atan2(dir.x,dir.z),minf(1,delta*5.0))
    var speed: float=r.speed*(1.55 if r.state=="flee" else 1.0)
    if human:
        var body:=node as CharacterBody3D
        body.velocity.x=dir.x*speed
        body.velocity.z=dir.z*speed
        body.velocity.y=maxf(-10,body.velocity.y-delta*14.0)
        body.move_and_slide()
        if dir.length_squared()>.001 and _distance(body.position,pos)<delta*.1:
            r.blocked=float(r.blocked)+delta
            if float(r.blocked)>.7: r.wait=0.0; r.blocked=0.0
        else: r.blocked=0.0
        if body.position.y<r.home.y-3.0:
            _unload(r)
            r.pos=r.home
            return
    else:
        var next:=_height(pos+dir*speed*delta,r.habitat)
        if r.habitat=="fly" or r.habitat=="fly_high":
            next.y+=sin(clock*2.7+float(r.phase))*.24
        if dir.length_squared()>.001 and not _space_clear(next,false):
            r.wait=0.0
        else: node.position=next
    r.pos=node.position

func tick(delta: float, hero: Vector3) -> void:
    if not is_instance_valid(root) or builder==null: return
    clock+=delta
    refresh-=delta
    if refresh<=0.0:
        refresh=.32
        if plants!=null: plants.tick(hero)
        _population(hero)
    for r in records:
        if is_instance_valid(r.node) and not r.node.is_queued_for_deletion():
            _step(r,delta,hero)
