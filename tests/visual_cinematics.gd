extends "res://tests/cinematics.gd"

# Render the actual director's camera, soundtrack captions and quest events.
# Never add a test camera, substitute geometry or overlay any text.
var folder:String

func _capture() -> Image:
    for i in range(2):
        await process_frame
        await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _record(g,kind:String) -> void:
    var previous:int=g.process_mode
    g.process_mode=Node.PROCESS_MODE_DISABLED
    _play_seconds(g.film,.95)
    _check_line(g,kind)
    var shot:Image=await _capture()
    assert(shot!=null and shot.get_width()>=640 and shot.get_height()>=360)
    assert(shot.save_png(folder.path_join("Film-CH7-"+kind+".png"))==OK)
    # Verify both the 3D content and that the caption actually appears in the
    # rendered pixels. Compare frozen frames with only the text hidden.
    var subtitle:Label=g.film.subtitle
    var viewport:=root.get_visible_rect()
    var location:=subtitle.get_global_rect()
    assert(viewport.encloses(location) and viewport.encloses(g.film.speaker.get_global_rect()))
    var scale:=Vector2(shot.get_size())/viewport.size
    var caption:=Rect2(location.position*scale,location.size*scale)
    subtitle.hide()
    var no_text:Image=await _capture()
    subtitle.show()
    var changed:=0
    var colors:Dictionary={}
    for y in range(0,shot.get_height(),2):
        for x in range(0,shot.get_width(),2):
            var a:=shot.get_pixel(x,y)
            if caption.has_point(Vector2(x,y)) and a.r>.65 and a.g>.65 and a.b>.65:
                var b:=no_text.get_pixel(x,y)
                if a.get_luminance()-b.get_luminance()>.18:changed+=4
            if y>shot.get_height()*.2 and y<shot.get_height()*.68:
                colors[Vector3i(a.r8/8,a.g8/8,a.b8/8)]=true
    print("CINEMATIC ",kind," caption pixels ",changed," center colors ",colors.size())
    assert(changed>100 and colors.size()>15,"Missing caption or blank 3D image")
    g.process_mode=previous

func _run() -> void:
    folder=OS.get_environment("FILM_QA_DIR")
    if folder.is_empty():folder=ProjectSettings.globalize_path("user://film-proof")
    assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
    root.size=Vector2i(960,540)
    var g=_new_station()
    await process_frame
    await _record(g,"intro")
    g.film.skip()
    _rescue(g,g.creatures[0])
    await _record(g,"rescue")
    g.film.skip()
    for i in range(1,g.creatures.size()):
        _rescue(g,g.creatures[i])
        g.film.skip()
    _portal(g)
    await _record(g,"outro")
    g.film.next_line()
    assert(_check_line(g,"outro")==Lines.OUTRO[6][2],"Incomplete side quest was credited")
    g.film.skip()
    assert(g.chapter_complete and not g.side_done and not g.builder.station.train_running)
    print("CINEMATICS VISUAL PASS 3 FRAMES")
    quit()
