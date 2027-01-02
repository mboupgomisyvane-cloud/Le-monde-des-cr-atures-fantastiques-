extends SceneTree
const World=preload("res://scripts/world_builder.gd")
const Catalog=preload("res://scripts/ambient_catalog.gd")

func _initialize() -> void:
    call_deferred("_run")

func require(ok: bool, message: String) -> void:
    if not ok:
        push_error("AMBIENT TEST FAIL: "+message)
        quit(1)
        assert(ok,message)

func _run() -> void:
    var files:=0
    for ch in range(1,6):
        for row in Catalog.PEOPLE[ch-1]+Catalog.FAUNA[ch-1]:
            require(ResourceLoader.exists(Catalog.ROOT+row[0]),"original GLB missing: "+row[0])
            files+=1
        var scene:=Node3D.new()
        root.add_child(scene)
        var b:=World.new()
        b.build(scene,ch,[])
        var life: RefCounted=b.life
        var humans:=0
        var fauna:=0
        var all_species: Dictionary={}
        for r in life.records:
            all_species[r.file]=true
            if r.kind=="human": humans+=1
            else: fauna+=1
        require(humans>=12 and fauna>=60,"resident density CH"+str(ch))
        require(all_species.size()==Catalog.PEOPLE[ch-1].size()+Catalog.FAUNA[ch-1].size()+Catalog.MODULAR[ch-1].size(),"every original and modular asset represented")
        require(life.plants.count>=160 and life.plants.species_counts.size()==2,"plant coverage")
        var hero: Vector3=b.spawn
        # Run against real physics space, but accelerate the autonomous time.
        await physics_frame
        await physics_frame
        for i in range(20):
            life.tick(.34,hero)
            await physics_frame
        var people_live:=0
        var fauna_live:=0
        var positions: Dictionary={}
        for r in life.records:
            if not is_instance_valid(r.node): continue
            require(r.node.has_meta("source_glb"),"GLB not loaded")
            require(is_instance_valid(r.anim) and r.anim.get_animation_list().size()>=4,"real animation clips")
            require(not r.node.is_in_group("interactable"),"ambient must be separate from quests")
            positions[r.node.get_instance_id()]=r.node.position
            if r.kind=="human":
                people_live+=1
                require(r.node is CharacterBody3D and r.node.get_child(0) is CollisionShape3D,"solid humans")
            else: fauna_live+=1
        require(people_live>=2 and people_live<=life.PEOPLE_LIMIT,"human streaming CH"+str(ch))
        require(fauna_live>=8 and fauna_live<=life.ANIMAL_LIMIT,"animal streaming CH"+str(ch))
        for i in range(90):
            life.tick(.16,hero)
            await physics_frame
        var moved:=0
        for r in life.records:
            if not is_instance_valid(r.node): continue
            if positions.has(r.node.get_instance_id()) and r.node.position.distance_to(positions[r.node.get_instance_id()])>.12:
                moved+=1
        require(moved>=3,"autonomous movement CH"+str(ch))
        # Advance to the next part of the map; former population must be evicted.
        var old_ids:=positions.keys()
        hero.z-=160.0
        for i in range(15):
            life.tick(.35,hero)
            await physics_frame
        for r in life.records:
            if is_instance_valid(r.node):
                require(r.node.get_instance_id() not in old_ids or life._distance(r.home,hero)<life.RETAIN_RANGE,"distant actors streaming")
        print("AMBIENT CH",ch,": ",humans," human residents, ",fauna," fauna, ",life.plants.count," plants; live ",people_live,"/",fauna_live,", autonomous movement ",moved)
        scene.queue_free()
        await process_frame
        await process_frame
        require(life.builder==null,"release old chapter")
    require(files==45,"45 original animated GLB models")
    print("AMBIENT FIVE BIOMES / 45 GLB / AUTONOMOUS LIFE / STREAMING / COLLISIONS PASS")
    quit()
