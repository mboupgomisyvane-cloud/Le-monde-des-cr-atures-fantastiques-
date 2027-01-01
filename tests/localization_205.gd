extends SceneTree
func _initialize():
    call_deferred("_test")
func _test():
    var l = root.get_node("L10n")
    var cfg := ConfigFile.new()
    assert(l.ready_catalog)
    assert(l._source.size() >= 900)
    var phrases := ["Jouer","Continuer","Réglages","Quitter","Langue","Il était une fois, un monde semblable au nôtre…","CHAPITRE 8 • ROYAUME DES BONBONS"]
    for code in l.LANG_CODES:
        assert(l.set_language(code))
        assert(cfg.load("user://language.cfg")==OK and cfg.get_value("localization","language")==code)
        assert(l.is_rtl()==(code=="ar"))
        for phrase in phrases:
            assert(l.display(phrase)!=phrase or code=="fr",code+" / "+phrase)
        var menu = load("res://scenes/menu.tscn").instantiate()
        root.add_child(menu)
        assert(menu.get_node("Jouer").text==l.t("Jouer"))
        assert(menu.get_node("LanguageSelector").text.contains(l.language_name()))
        menu._show_languages()
        var dialog = menu.get_node("LanguageDialog")
        assert(dialog.find_children("Language_*","Button",true,false).size()==9)
        assert(dialog.title==l.t("Choisir une langue"))
        assert(l.font()!=null)
        for c in l.t("Jouer"):
            assert(l.font().has_char(c.unicode_at(0)), code + " missing glyph")
        print("LOCALE MENU AND GLYPHS PASS ",code," / ", menu.get_node("Jouer").text)
        menu.queue_free()
        await process_frame
    assert(l.set_language("fr"))
    print("ALL NINE LOCALES / CATALOG / MENU / PREFERENCES / FONT PASS")
    quit()
