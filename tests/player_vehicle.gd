extends SceneTree

func _initialize() -> void:
    call_deferred("_test")

func _frames(count: int) -> void:
    for i in range(count):
        await physics_frame

func _test() -> void:
    var updater=root.get_node("Updater")
    updater.resume_game=false
    var city=load("res://scenes/main.tscn").instantiate()
    city.chapter=4
    city.highest_chapter=4
    root.add_child(city)
    current_scene=city
    city._build_touch_controls()
    await _frames(3)
    assert(get_nodes_in_group("city_cars").size()==4)
    assert(get_nodes_in_group("player_city_vehicle").size()==1)
    var car=city.player_car
    var hero=city.player
    var controls=city.mobile_controls
    hero.position=car.position+Vector3(2.45,.1,0)
    await _frames(3)
    city.interact()
    assert(hero.is_driving() and hero.collision_layer==0 and car.occupied)
    assert(controls.driving and controls.control_count()==4)
    assert(city._interaction_caption()=="SORTIR")
    assert(hero.camera_pivot.get_node("CameraArm").spring_length>8)
    var start:Vector3=car.position
    assert(controls.on_touch(10,controls.joystick_center+Vector2(0,-85),true))
    await _frames(108)
    print("Forward speed ",car.speed," moved ",start.distance_to(car.position))
    assert(car.speed>7 and start.distance_to(car.position)>6)
    assert(hero.position.distance_to(car.position)<.01)
    var old_yaw:float=car.rotation.y
    controls.on_drag(10,controls.joystick_center+Vector2(50,-65))
    await _frames(22)
    assert(absf(angle_difference(old_yaw,car.rotation.y))>.08)
    city.interact()
    assert(hero.is_driving(),"cannot exit a moving vehicle")
    assert(controls.on_touch(11,controls.button_centers.jump,true))
    await _frames(60)
    assert(absf(car.speed)<.5)
    controls.on_touch(10,controls.joystick_center,false)
    controls.on_touch(11,controls.button_centers.jump,false)
    assert(controls.on_touch(10,controls.joystick_center+Vector2(0,85),true))
    await _frames(46)
    assert(car.speed<-2.0)
    controls.on_touch(11,controls.button_centers.jump,true)
    await _frames(35)
    controls.on_touch(10,controls.joystick_center,false)
    controls.on_touch(11,controls.button_centers.jump,false)
    city.interact()
    assert(not hero.is_driving() and hero.collision_layer==1 and not car.occupied)
    assert(hero.position.distance_to(car.position)>1.9)
    assert(controls.control_count()==6)
    print("PLAYER VEHICLE / MOUNT / TOUCH / DRIVE / STEER / REVERSE / BRAKE / DISMOUNT PASS")
    # Collision test: a static wall blocks the actual vehicle rather than allowing clipping.
    car.position=Vector3(0,.1,205)
    car.rotation.y=0
    hero.position=car.position+Vector3(2.5,.1,0)
    await _frames(4)
    city.interact()
    assert(hero.is_driving())
    var wall:=StaticBody3D.new()
    var shape:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=Vector3(7,3,1)
    shape.shape=box
    wall.add_child(shape)
    city.add_child(wall)
    wall.position=Vector3(0,1.5,194)
    controls.on_touch(20,controls.joystick_center+Vector2(0,-85),true)
    await _frames(150)
    assert(car.position.z>196.0,"car must not cross wall")
    assert(absf(car.speed)<2)
    controls.on_touch(20,controls.joystick_center,false)
    wall.queue_free()
    # Portal cannot teleport a vehicle outside chapter 4.
    city.return_portal_armed=true
    city.prev_z=city.return_portal.position.z-1
    hero.position=city.return_portal.position+Vector3(0,0,.4)
    city._check_portal()
    assert(city.chapter==4 and not city.transitioning and not city.return_portal_armed)
    hero.position=car.position
    city._save_progress()
    var cfg:=ConfigFile.new()
    assert(cfg.load(city.SAVE_PATH)==OK)
    var saved:Vector3=cfg.get_value("chapter","city_car_position")
    assert(saved.distance_to(car.position)<.01)
    assert(cfg.get_value("chapter","position").distance_to(saved)>1.9)
    city.queue_free()
    await process_frame
    updater.resume_game=true
    var restored=load("res://scenes/main.tscn").instantiate()
    root.add_child(restored)
    current_scene=restored
    await _frames(4)
    assert(restored.chapter==4 and not restored.player.is_driving())
    assert(restored.player_car.position.distance_to(saved)<.02)
    assert(get_nodes_in_group("player_city_vehicle").size()==1 and get_nodes_in_group("city_cars").size()==4)
    print("PLAYER VEHICLE / COLLISIONS / PORTAL SAFETY / PERSISTENT PARKING PASS")
    quit()
