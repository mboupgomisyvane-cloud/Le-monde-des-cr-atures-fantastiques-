extends SceneTree
# Test independently of the huge world scenes; same autoload used in every chapter.
func _initialize() -> void:
    call_deferred("_verify")

func _verify() -> void:
    var d = root.get_node("AudioDirector")
    await process_frame
    var w := Node3D.new()
    root.add_child(w)
    var hero := Node3D.new()
    w.add_child(hero)
    for i in range(1,11):
        d.enter_chapter(w,i,hero)
        assert(d.chapter==i)
        assert(d.requested_track=="chapter_%02d"%i)
        assert(d.music[d.music_index].stream != null)
        assert(d.music[d.music_index].stream.loop)
        assert(d.environment.stream != null and d.environment.stream.loop)
    for filename in ["rain","storm","snow","bird","frog","horse","wolf","cat","goat","duck","owl","cinema"]:
        assert(d._stream(filename,filename in ["rain","storm","snow","cinema"])!=null)
    var speech := AudioStreamPlayer.new()
    w.add_child(speech)
    speech.bus=&"Voice"
    speech.stream=d._stream("bird",false)
    speech.play()
    d.begin_cinema(w,speech)
    assert(d.cinema and d.requested_track=="cinema")
    d._process(0.5)
    assert(d.music[d.music_index].volume_db <= -27.0)
    d.end_cinema(w)
    assert(not d.cinema and d.requested_track=="chapter_10")
    d.enter_chapter(w,1,hero)
    d._set_weather("rain")
    assert(d.weather_particles != null and d.weather_particles.emitting)
    assert(d.weather.stream != null)
    d._set_weather("")
    assert(not d.weather_particles.emitting)
    d.enter_chapter(w,9,hero)
    d.weather_timer=0.
    d._weather_tick(1.)
    assert(d.weather_name=="")
    var creature := Node3D.new()
    creature.name="Canard des roseaux"
    w.add_child(creature)
    creature.add_to_group("ambient_fauna")
    assert(d._animal_name(creature)=="duck")
    d.play_animal(creature,"duck")
    assert(d.animal_players.size()==1)
    d.begin_cinema(w,speech)
    assert(d.animal_players.is_empty())
    d.end_cinema(w)
    d.set_volume(0,0.)
    assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
    d.set_volume(0,.85)
    assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
    d.enter_menu()
    assert(d.chapter==0 and not d.cinema)
    speech.stop()
    speech.stream=null
    d.stop_all()
    w.queue_free()
    await create_timer(.2).timeout
    await process_frame
    print("TEN CHAPTER MUSIC / TEN AMBIENCES / CINEMA DUCK / WEATHER / SPATIAL FAUNA / MIX SETTINGS PASS")
    quit()
