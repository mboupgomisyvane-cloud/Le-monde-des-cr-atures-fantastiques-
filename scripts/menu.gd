extends Control

const GAME := "res://scenes/main.tscn"
const SAVE := "user://chapter1.cfg"
var options: CanvasLayer

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var art := TextureRect.new()
    art.texture = preload("res://assets/ui/menu.webp")
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_SCALE
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(art)
    _art_button("Jouer", Rect2(0.337, 0.476, 0.326, 0.113), _new_game)
    _art_button("Continuer", Rect2(0.348, 0.595, 0.304, 0.102), _continue_game)
    _art_button("Réglages", Rect2(0.348, 0.706, 0.304, 0.101), _settings)
    _art_button("Quitter", Rect2(0.348, 0.816, 0.304, 0.103), func(): get_tree().quit())
    var version := Label.new()
    version.text = "v" + str(ProjectSettings.get_setting("application/config/version", "1.1.2"))
    version.position = Vector2(14, 679)
    version.add_theme_font_size_override("font_size", 22)
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color("#071323")
    bg.content_margin_left = 4
    bg.content_margin_right = 4
    version.add_theme_stylebox_override("normal", bg)
    add_child(version)
    var bonus:=Button.new()
    bonus.name="Chapter8Direct"
    bonus.text="CHAPITRE 8\nRoyaume des Bonbons"
    bonus.position=Vector2(24,92)
    bonus.custom_minimum_size=Vector2(285,84)
    bonus.add_theme_font_size_override("font_size",23)
    var candy_style:=StyleBoxFlat.new()
    candy_style.bg_color=Color("#632b51")
    candy_style.border_color=Color("#ffd99f")
    candy_style.set_border_width_all(3)
    candy_style.set_corner_radius_all(15)
    candy_style.content_margin_left=15
    candy_style.content_margin_right=15
    bonus.add_theme_stylebox_override("normal",candy_style)
    var candy_focus:=candy_style.duplicate() as StyleBoxFlat
    candy_focus.bg_color=Color("#93436c")
    bonus.add_theme_stylebox_override("hover",candy_focus)
    bonus.add_theme_stylebox_override("pressed",candy_focus)
    bonus.add_theme_stylebox_override("focus",candy_focus)
    bonus.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/chapter8_preview.tscn"))
    add_child(bonus)
    Updater.update_available.connect(_show_update)
    if Updater.available_url != "":
        _show_update()

func _art_button(caption: String, bounds: Rect2, callback: Callable) -> void:
    var button := Button.new()
    button.name = caption
    button.tooltip_text = caption
    button.anchor_left = bounds.position.x
    button.anchor_top = bounds.position.y
    button.anchor_right = bounds.end.x
    button.anchor_bottom = bounds.end.y
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    var clear := StyleBoxEmpty.new()
    button.add_theme_stylebox_override("normal", clear)
    button.add_theme_stylebox_override("disabled", clear)
    var hover := StyleBoxFlat.new()
    hover.bg_color = Color(0.8, 0.9, 1.0, 0.10)
    hover.border_color = Color(0.8, 0.95, 1.0, 0.55)
    hover.set_border_width_all(2)
    hover.set_corner_radius_all(18)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("focus", hover)
    button.add_theme_stylebox_override("pressed", hover)
    button.pressed.connect(callback)
    add_child(button)

func _new_game() -> void:
    if FileAccess.file_exists(SAVE):
        var dialog := ConfirmationDialog.new()
        dialog.title = "Nouvelle partie"
        dialog.dialog_text = "Recommencer le chapitre ? Ta progression actuelle sera remplacée."
        dialog.confirmed.connect(func(): _launch(false))
        add_child(dialog)
        dialog.popup_centered()
    else:
        _launch(false)

func _continue_game() -> void:
    if not FileAccess.file_exists(SAVE):
        var dialog := AcceptDialog.new()
        dialog.title = "Continuer"
        dialog.dialog_text = "Aucune sauvegarde. Sélectionne Jouer."
        add_child(dialog)
        dialog.popup_centered()
        return
    var campaign:=ConfigFile.new()
    var ch8:=ConfigFile.new()
    if campaign.load(SAVE)==OK and int(campaign.get_value("chapter","index",1))==7 and bool(campaign.get_value("chapter","finished",false)) and ch8.load("user://chapter8_preview.cfg")==OK and bool(ch8.get_value("campaign","active",false)):
        get_tree().change_scene_to_file("res://scenes/chapter8_preview.tscn")
        return
    _launch(true)

func _launch(resume: bool) -> void:
    Updater.resume_game = resume
    get_tree().change_scene_to_file(GAME if resume else "res://scenes/story_intro.tscn")

func _settings() -> void:
    Updater.show_settings(self)

func _show_update() -> void:
    if has_node("UpdateNotice"):
        return
    var hint := Button.new()
    hint.name = "UpdateNotice"
    hint.text = "Nouvelle version disponible"
    hint.position = Vector2(16, 16)
    hint.pressed.connect(_settings)
    add_child(hint)

