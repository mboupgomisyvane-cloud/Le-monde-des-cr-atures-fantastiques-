extends SceneTree
const Horse=preload("res://scripts/player_horse.gd")
func _initialize()->void:call_deferred("_test")
func add_box(stage:Node3D,at:Vector3,extent:Vector3)->void:
    var body:=StaticBody3D.new()
    stage.add_child(body)
    body.position=at
    var c:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=extent
    c.shape=box
    body.add_child(c)
func _test()->void:
    var scene:=Node3D.new()
    root.add_child(scene)
    add_box(scene,Vector3(0,-.25,0),Vector3(50,.5,50))
    add_box(scene,Vector3(0,.4,-5.7),Vector3(4,.8,.42))
    var horse=Horse.new()
    scene.add_child(horse)
    horse.position=Vector3(0,.15,0)
    if ResourceLoader.exists(Horse.PATH):
        horse.configure()
    else:
        var col:=CollisionShape3D.new()
        var box:=BoxShape3D.new()
        box.size=Vector3(.8,2,2.4)
        col.shape=box
        col.position.y=1.03
        horse.add_child(col)
        horse.horse_collision=col
        horse.floor_snap_length=.45
    horse.set_occupied(true)
    for i in range(20):
        await physics_frame
        horse.drive(Vector2.ZERO,false,false,1.0/60)
    assert(horse.is_on_floor())
    # accelerate to the obstacle, then jump without teleporting/scipping collision.
    for i in range(40):
        await physics_frame
        horse.drive(Vector2(0,-1),false,true,1.0/60)
    var start_y:float=horse.position.y
    horse.request_jump()
    var max_y:float=start_y
    for i in range(88):
        await physics_frame
        horse.drive(Vector2(0,-1),false,true,1.0/60)
        max_y=maxf(max_y,horse.position.y)
        if i==22:horse.request_jump() # A second mid-air press cannot launch again.
    assert(max_y>start_y+1.25)
    assert(horse.position.z<-8.0,"Horse must clear the physical barrier")
    assert(horse.is_on_floor() and not horse.jumping)
    print("HORSE JUMP PASS / PHYSICAL OBSTACLE / NO DOUBLE JUMP / LANDING / HEIGHT ",max_y-start_y)
    scene.queue_free()
    quit()
