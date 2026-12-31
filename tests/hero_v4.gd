extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Player=preload("res://scripts/player.gd")
const Story=preload("res://scripts/story_intro.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
func _initialize():
    call_deferred("_test")
func _test():
    var stage:=Node3D.new()
    root.add_child(stage)
    var hero:=CharacterBody3D.new()
    hero.set_script(Player)
    stage.add_child(hero)
    hero.set_physics_process(false)
    var visual:=Models.attach(hero,Models.PLAYER,1.8)
    assert(visual!=null and String(visual.get_meta("source_glb"))==Models.PLAYER)
    var bounds:=Models.mesh_bounds(visual)
    assert(absf(bounds.size.y-1.8)<.03)
    assert(absf(bounds.position.y)<.03)
    var skeleton:=visual.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
    assert(skeleton.get_bone_count()==57)
    var ap:=Models.animation_player(visual)
    assert(ap.get_animation_list().size()>=44)
    var pivot:=Node3D.new()
    hero.add_child(pivot)
    hero.configure_model(visual,null,null,pivot)
    for clip in ["idle_breath","idle_weight_shift","look_around","stretch","walk","run","sprint","jump","fall","crouch","crouch_walk","attack_melee","ride","ride_trot","ride_gallop","wave","talk"]:
        assert(ap.has_animation(clip),clip)
        ap.play(clip)
        ap.advance(.15)
        assert(ap.current_animation==clip)
    var face:=visual.find_child("BODY__Tete_reconstruite",true,false) as MeshInstance3D
    var exact_face:=face.mesh
    for ch in range(1,11):
        Wardrobe.apply(visual,ch)
        await process_frame
        assert(visual.get_meta("wardrobe_chapter")==ch)
        assert(face.mesh==exact_face and skeleton.get_bone_count()==57)
        for part in visual.find_children("OUTFIT_*","MeshInstance3D",true,false):
            assert(part.skin!=null and part.material_override is ShaderMaterial)
        for pose in ["walk","sprint","jump","attack_melee"]:
            ap.play(pose)
            ap.advance(.1)
    Wardrobe.apply(visual,1)
    assert(visual.get_meta("wardrobe_chapter")==1)
    print("WARDROBE 10 COSTUMES / 57 BONES / ORIGINAL FACE / ANIMATION / RETURN PASS")
    var intro:=Story.new()
    root.add_child(intro)
    intro.set_process(false)
    for t in [0.0,5.0,16.0,23.0,31.0,38.0,46.0,58.0,67.0]:
        intro.clock=t
        intro.update_frame()
        await process_frame
        if t==16.0 or t==23.0:
            assert(intro.group!=null and intro.group.find_children("*","Skeleton3D",true,false).size()>=1)
    intro.finish()
    intro.queue_free()
    stage.queue_free()
    await process_frame
    print("HERO V4 / 57 BONES / ANIMATIONS / PROLOGUE PASS")
    quit()
