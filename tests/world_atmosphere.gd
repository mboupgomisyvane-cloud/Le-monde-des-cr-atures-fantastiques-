extends SceneTree

const World=preload("res://scripts/world_builder.gd")
const Quality=preload("res://scripts/visual_quality.gd")
func _initialize():
    OS.set_environment("CHK_SKIP_FILMS","1")
    call_deferred("_test")

func _test():
    var unique:Dictionary={}
    for chapter in range(1,11):
        var stage:=Node3D.new()
        root.add_child(stage)
        var wb=World.new()
        wb.chapter=chapter
        wb.world=stage
        if chapter<=8:
            wb._environment()
            var env:Environment=stage.find_children("*","WorldEnvironment",true,false)[0].environment
            var sun:DirectionalLight3D=stage.find_children("*","DirectionalLight3D",true,false)[0]
            unique[str(env.fog_light_color)]=true
            if chapter==6:
                assert(sun.light_energy<.86 and env.ambient_light_energy<.40)
                assert(env.ambient_light_sky_contribution==0.)
                var olympus=preload("res://scripts/chapter6_world.gd").new()
                olympus.build(wb)
            else: wb._terrain(8,8,4)
        var hero:=CharacterBody3D.new()
        stage.add_child(hero)
        var a=Quality.attach_life(stage,hero,chapter)
        hero.position=Vector3(10,4,8)
        a._process(.05)
        for mat in a.linked:
            assert(mat.shader.get_shader_uniform_list().size()>0)
            assert(mat.get_shader_parameter("walker")==hero.position)
        if chapter==8:
            assert(a.get_node("Dragées").multimesh.instance_count>200)
            assert(a.get_node("Lanternes").multimesh.instance_count>100)
        if chapter==9:
            assert(a.belts.size()==4)
            assert(absf(a.belts[0].rotation.z)>.001)
        stage.queue_free()
        await process_frame
    assert(unique.size()==8)
    print("ATMOSPHERE PASS 10 CHAPTERS / 8 LIGHT RIGS / MARBLE / CANDIES / REACTIVE GEARS")
    quit()
