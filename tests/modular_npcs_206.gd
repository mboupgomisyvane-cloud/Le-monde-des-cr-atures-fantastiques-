extends SceneTree
const Models=preload("res://scripts/model_assets.gd")
const Catalog=preload("res://scripts/ambient_catalog.gd")
const Life=preload("res://scripts/ambient_life.gd")

func _initialize() -> void:
    call_deferred("_test")

func _test() -> void:
    var count:=0
    var names: Dictionary={}
    var life:=Life.new()
    var container:=Node3D.new()
    root.add_child(container)
    for group in Catalog.MODULAR:
        for file in group:
            assert(not names.has(file))
            names[file]=true
            var holder:=Node3D.new()
            container.add_child(holder)
            var path:String=Catalog.MODULAR_ROOT+file
            var model:=Models.attach(holder,path,1.70)
            assert(model!=null,path)
            assert(model.find_children("*","Skeleton3D",true,false).size()==1,path)
            var anim:=Models.animation_player(model)
            assert(anim!=null,path)
            for clip in ["idle","walk","run","interact","wave"]:
                Models.play_preferred(anim,[clip],false)
                assert(String(anim.current_animation).to_lower().contains(clip),path+" "+clip)
            var top: MeshInstance3D
            for node in model.find_children("*","MeshInstance3D",true,false):
                if String(node.name).to_lower().begins_with("clothing_top"):
                    top=node
                    break
            assert(top!=null,path+" modular clothing")
            var original:=top.get_active_material(0) as StandardMaterial3D
            assert(original!=null,path)
            var color:=original.albedo_color
            life._variation(model,4)
            assert(top.get_active_material(0)!=original,path+" shared material not cloned")
            assert(original.albedo_color==color,path+" original material mutated")
            assert((top.get_active_material(0) as StandardMaterial3D).albedo_color!=color,path+" tint missing")
            count+=1
            holder.queue_free()
            await process_frame
    assert(count==20)
    life._record(Catalog.MODULAR_ROOT+Catalog.MODULAR[0][0],"Resident",1.7,"human","ground",.93,3.8,Vector3.ZERO,"interact",4)
    assert(life.records[0].file==Catalog.MODULAR_ROOT+Catalog.MODULAR[0][0])
    container.queue_free()
    await process_frame
    print("20 MODULAR PNJ / SKELETON / FIVE ANIMATIONS / ISOLATED CLOTHING MATERIALS PASS")
    quit()
