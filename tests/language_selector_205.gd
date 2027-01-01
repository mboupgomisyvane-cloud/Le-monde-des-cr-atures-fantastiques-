extends SceneTree
func _initialize():
    call_deferred("_test")
func _test():
    var l = root.get_node("L10n")
    assert(l.set_language("fr"))
    assert(change_scene_to_file("res://scenes/menu.tscn")==OK)
    await scene_changed
    current_scene.get_node("LanguageSelector").pressed.emit()
    var dialog = current_scene.get_node("LanguageDialog")
    var en = dialog.find_child("Language_en",true,false)
    assert(en!=null)
    en.pressed.emit()
    await scene_changed
    assert(l.language=="en")
    assert(current_scene.get_node("Jouer").text=="Play")
    var cfg := ConfigFile.new()
    assert(cfg.load("user://language.cfg")==OK and cfg.get_value("localization","language")=="en")
    print("ACTUAL LANGUAGE BUTTON CALLBACK / RELOAD / PERSISTENCE PASS")
    current_scene.get_node("LanguageSelector").pressed.emit()
    var ar = current_scene.get_node("LanguageDialog").find_child("Language_ar",true,false)
    ar.pressed.emit()
    await scene_changed
    assert(l.language=="ar" and current_scene.get_node("Jouer").text=="العب")
    print("ARABIC BUTTON CALLBACK PASS")
    quit()
