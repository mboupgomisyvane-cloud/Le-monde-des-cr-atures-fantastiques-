extends SceneTree
const World=preload("res://scripts/world_builder.gd")
const Quality=preload("res://scripts/visual_quality.gd")
func _initialize():call_deferred("_test")
func _test():
    var unique:Dictionary={}
    for chapter in range(1,9):
        var stage:=Node3D.new()
        root.add_child(stage)
        var wb=World.new()
        wb.chapter=chapter
        wb.world=stage
        wb._environment()
        var e:WorldEnvironment=stage.find_children("*","WorldEnvironment",true,false)[0]
        var light:DirectionalLight3D=stage.find_children("*","DirectionalLight3D",true,false)[0]
        if chapter==8:Quality.light_environment(e.environment,light,8)
        unique[str(e.environment.fog_light_color)]=true
        assert(e.environment.adjustment_enabled)
        assert(light.shadow_enabled and light.directional_shadow_max_distance>=60)
        var stone:StandardMaterial3D=wb.color_mat("stone",Color("#929395"))
        var stone2:StandardMaterial3D=wb.color_mat("stone2",Color("#a1a1a1"))
        assert(stone.normal_enabled and stone.albedo_texture==stone2.albedo_texture)
        var glow:StandardMaterial3D=wb.color_mat("portal",Color.SKY_BLUE,1.3)
        assert(glow.emission_enabled and glow.albedo_texture==null)
        if chapter<8: wb._terrain(8,8,4)
        stage.queue_free()
        await process_frame
    assert(unique.size()==8)
    print("GRAPHICS 8 PALETTES / SHARED PBR MATERIALS / TERRAIN / GLOW PASS")
    quit()
