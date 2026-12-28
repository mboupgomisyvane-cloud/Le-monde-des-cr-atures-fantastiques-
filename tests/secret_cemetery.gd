extends SceneTree
const Builder = preload("res://scripts/world_builder.gd")
const Models = preload("res://scripts/model_assets.gd")

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var scene := Node3D.new()
    root.add_child(scene)
    var builder := Builder.new()
    var occupied: Array[Vector3] = []
    builder.build(scene,3,occupied)
    await process_frame
    await physics_frame
    await physics_frame
    var secret := scene.get_node_or_null("CimetiereSecret") as Node3D
    assert(secret!=null,"Missing cemetery")
    assert(secret.position.distance_to(Vector3(121,0,-174))<.1)
    var meshes := secret.find_children("*","MeshInstance3D",true,false)
    var bodies := secret.find_children("*","StaticBody3D",true,false)
    print("CEMETERY ",meshes.size()," meshes, ",bodies.size()," solid collision bodies")
    assert(meshes.size()>=24 and bodies.size()>=6)
    var ap := Models.animation_player(secret)
    assert(ap!=null and ap.is_playing())
    var a := ap.get_animation(ap.current_animation)
    assert(a.get_track_count()>=12 and a.loop_mode==Animation.LOOP_LINEAR)
    var space := scene.get_world_3d().direct_space_state
    var gate_ray := PhysicsRayQueryParameters3D.create(Vector3(121,1.1,-152),Vector3(121,1.1,-161))
    assert(space.intersect_ray(gate_ray).is_empty(),"Secret gate blocked")
    var boundary_ray := PhysicsRayQueryParameters3D.create(Vector3(138,1.1,-174),Vector3(141,1.1,-174))
    assert(not space.intersect_ray(boundary_ray).is_empty(),"Perimeter collision missing")
    for p in [Vector3(92,0,-144),Vector3(98,0,-149),Vector3(104,0,-152),Vector3(111,0,-153),Vector3(117,0,-154),Vector3(121,0,-155),Vector3(121,0,-163)]:
        var down := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2)
        assert(not space.intersect_ray(down).is_empty(),"No floor at "+str(p))
    print("SECRET CEMETERY TEST OK: open gateway, solid walls, walkable route")
    for asset in ["CH4-Renard-Runique-Anime.glb","CH4-Cerf-de-Cristal-Anime.glb","CH4-Cameleon-Enchante-Anime.glb"]:
        var node := (load("res://assets/glb/"+asset) as PackedScene).instantiate() as Node3D
        scene.add_child(node)
        var anim := Models.animation_player(node)
        assert(anim!=null and anim.get_animation_list().size()==5,asset)
        for clip in anim.get_animation_list():
            anim.play(clip)
            anim.seek(anim.get_animation(clip).length*.25,true)
            anim.advance(.1)
            assert(anim.get_animation(clip).get_track_count()>0,clip)
        print("ANIMAL ANIMATION TEST OK ",asset," ",anim.get_animation_list())
        node.queue_free()
    scene.queue_free()
    await process_frame
    quit(0)
