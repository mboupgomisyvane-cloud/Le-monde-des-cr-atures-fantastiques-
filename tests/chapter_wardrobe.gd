extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Wardrobe=preload("res://scripts/chapter_wardrobe.gd")
func _initialize():
    call_deferred("_test")
func _test():
    var h:=Node3D.new()
    root.add_child(h)
    var hero:=Models.attach(h,Models.PLAYER,1.8)
    assert(hero!=null)
    var rig:=hero.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
    var face:=hero.find_child("BODY__Tete_reconstruite",true,false) as MeshInstance3D
    var original_face:=face.mesh
    var anim:=Models.animation_player(hero)
    var count:=anim.get_animation_list().size()
    var unique:Dictionary={}
    for chapter in range(1,11):
        Wardrobe.apply(hero,chapter)
        await process_frame
        assert(hero.get_meta("wardrobe_chapter")==chapter)
        unique[hero.get_meta("wardrobe_name")]=true
        assert(rig.get_bone_count()==57 and face.mesh==original_face)
        assert(anim.get_animation_list().size()==count)
        for mesh in hero.find_children("OUTFIT_*","MeshInstance3D",true,false):
            assert(mesh.material_override is ShaderMaterial)
            assert(mesh.skin!=null)
        for clip in ["idle_breath","walk","sprint","jump","attack_melee","ride"]:
            assert(anim.has_animation(clip))
            anim.play(clip)
            anim.advance(.10)
        var arms:=hero.find_child("BODY__Bras_Peau_L",true,false) as MeshInstance3D
        assert((arms.material_override==null)==(chapter==5))
    assert(unique.size()==10)
    Wardrobe.apply(hero,1)
    assert(hero.get_meta("wardrobe_chapter")==1)
    h.queue_free()
    await process_frame
    print("WARDROBE 10 COSTUMES / 57 BONES / ORIGINAL FACE / ANIMATION / RETURN PASS")
    quit()
