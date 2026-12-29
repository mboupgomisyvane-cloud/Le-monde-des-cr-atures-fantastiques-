extends SceneTree
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var scene:=load("res://scenes/chapter5_faune.tscn") as PackedScene
    if scene==null:
        push_error("CH5 scene not loadable")
        quit(1)
        return
    var g:=scene.instantiate()
    root.add_child(g)
    current_scene=g
    await process_frame
    var failed: bool=g.animals.size()!=5
    for a in g.animals:
        var n: Node3D=a.node
        var ap: AnimationPlayer=a.ap
        g.player.position=n.position+Vector3(0,0,4)
        await process_frame
        if not n.visible or ap==null: failed=true
        var count:=0
        for clip in ap.get_animation_list():
            if not String(clip).ends_with("_clean"):continue
            count+=1
            ap.play(clip)
            ap.seek(ap.get_animation(clip).length*.43,true)
            ap.advance(0.0)
        if count!=4: failed=true
        print("CH5 MODEL ",n.name," clips ",ap.get_animation_list().size()," curated ",count," visible ",n.visible)
    if failed:
        push_error("CH5 preview failed")
        quit(1)
    else:
        print("CH5 FIVE ORIGINAL MODELS / CURATED CLIPS / VISIBILITY PASS")
        quit(0)
