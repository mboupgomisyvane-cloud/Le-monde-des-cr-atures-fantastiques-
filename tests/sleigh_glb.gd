extends SceneTree
const Level=preload("res://scenes/chapter9.tscn")
const PATH="res://assets/ch9/CHK-Traineau-Noel-v1.0.glb"
func _initialize()->void:
    OS.set_environment("CHK_SKIP_FILMS","0")
    call_deferred("_test")
func _test()->void:
    var game=Level.instantiate()
    root.add_child(game)
    current_scene=game
    await process_frame
    assert(game.sleigh.get_meta("source_glb")==PATH)
    assert(game.sleigh_model.get_meta("source_glb")==PATH)
    assert(game.sleigh_anim!=null)
    for clip in ["Repos","Embarquement","Trajet","Freinage","Arrivee"]:
        assert(game.sleigh_anim.has_animation(clip))
    assert(game.sleigh_collision.collision_layer==1)
    assert(game.film.active and game.film.kind=="intro" and game.film.framing=="sleigh_intro")
    assert(game.film.focus.distance_to(game.sleigh.global_position)<3.0)
    var shot:Transform3D=game.film.camera.global_transform
    game.film.step(.7)
    assert(not shot.is_equal_approx(game.film.camera.global_transform))
    game.film.skip()
    var start:Vector3=game.sleigh.position
    game._departure()
    assert(game.departure_active and game.sleigh_anim.current_animation=="Embarquement")
    for i in 500:
        await process_frame
        if not game.departure_active:break
    assert(not game.departure_active and game.player.is_physics_processing())
    assert(game.sleigh.position.distance_to(start)>9.0 and game.sleigh.position.y>6.0)
    assert(game.sleigh_anim.current_animation=="Arrivee")
    for elf in game.elves:assert(game.sleigh_chassis.is_ancestor_of(elf))
    assert(game.sleigh_collision.collision_layer==0)
    print("SLEIGH GLB PASS / ORIGINAL FIVE CLIPS / INTRO CAMERA / ELVES / TAKEOFF AND ARRIVAL")
    quit()
