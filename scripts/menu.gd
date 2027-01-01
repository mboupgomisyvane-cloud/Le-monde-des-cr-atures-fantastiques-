extends Control

const GAME := "res://scenes/main.tscn"
const Campaign=preload("res://scripts/late_campaign.gd")
const Archive=preload("res://scripts/cinema_archive.gd")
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
    var cinema:=Button.new()
    cinema.name="Cinematiques"
    cinema.text="▶  CINÉMATIQUES"
    cinema.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    cinema.offset_left=-290
    cinema.offset_right=-24
    cinema.offset_top=108
    cinema.offset_bottom=171
    cinema.add_theme_font_size_override("font_size",22)
    cinema.add_theme_color_override("font_color",Color("#ffdd85"))
    cinema.pressed.connect(_cinema_gallery)
    add_child(cinema)
    if get_tree().root.has_meta("reopen_cinema_gallery"):
        get_tree().root.remove_meta("reopen_cinema_gallery")
        _cinema_gallery.call_deferred()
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
    if PlayAccess.has_review_access_option():
        var reviewer := Button.new()
        reviewer.name = "ReviewAccess"
        reviewer.text = "Review access / Accès évaluateur"
        reviewer.position = Vector2(16, 615)
        reviewer.custom_minimum_size = Vector2(295, 45)
        reviewer.add_theme_font_size_override("font_size", 16)
        reviewer.pressed.connect(_show_review_access)
        add_child(reviewer)
    if PlayAccess.is_play_distribution():
        var privacy := Button.new()
        privacy.name = "PrivacyPolicy"
        privacy.text = "Confidentialité"
        privacy.position = Vector2(16, 560)
        privacy.custom_minimum_size = Vector2(295, 45)
        privacy.add_theme_font_size_override("font_size", 16)
        privacy.pressed.connect(_show_privacy_policy)
        add_child(privacy)
    Updater.update_available.connect(_show_update)
    if Updater.available_url != "":
        _show_update()

const PRIVACY_URL := "https://sync30.onrender.com/confidentialite-creatures-fantastiques.html"

func _show_privacy_policy() -> void:
    var dialog := AcceptDialog.new()
    dialog.name = "PrivacyPolicyDialog"
    dialog.title = "Politique de confidentialité"
    dialog.ok_button_text = "Fermer"
    var panel := VBoxContainer.new()
    panel.custom_minimum_size = Vector2(520, 200)
    dialog.add_child(panel)
    var summary := Label.new()
    summary.text = "Sync 30 Numérique — Créatures Fantastiques\n\nTes sauvegardes et réglages restent sur ton appareil. Aucun compte de jeu, aucune publicité, aucun chat. Les paiements sont gérés par Google Play : le jeu conserve uniquement le justificatif signé pour vérifier et restaurer l’accès acheté. Les textes prédéfinis du jeu peuvent être lus par la synthèse vocale Android.\n\nTu peux effacer les données locales dans les paramètres Android. Pour connaître les détails, le contact de l’éditeur et tes droits, consulte la politique complète."
    summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    panel.add_child(summary)
    var link := Button.new()
    link.name = "OpenPrivacyPolicy"
    link.text = "Lire la politique complète (site officiel)"
    panel.add_child(link)
    var status := Label.new()
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    panel.add_child(status)
    link.pressed.connect(func():
        if OS.shell_open(PRIVACY_URL) != OK:
            status.text = "Adresse : " + PRIVACY_URL
    )
    dialog.visibility_changed.connect(func():
        if not dialog.visible:
            dialog.queue_free()
    )
    add_child(dialog)
    dialog.popup_centered()

func _show_review_access() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "Google Play review / Évaluation"
    dialog.dialog_hide_on_ok = false
    dialog.ok_button_text = "Validate / Valider"
    var panel := VBoxContainer.new()
    panel.custom_minimum_size = Vector2(470, 160)
    dialog.add_child(panel)
    var label := Label.new()
    label.text = "Enter the private reviewer access code.\nCode réservé à l’évaluation Google Play."
    panel.add_child(label)
    var code := LineEdit.new()
    code.placeholder_text = "Reviewer access code"
    code.secret = true
    code.max_length = 60
    panel.add_child(code)
    var status := Label.new()
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    panel.add_child(status)
    var verify := func():
        if PlayAccess.authorize_review(code.text):
            code.clear()
            code.editable = false
            status.text = "Review access active: chapters 1–10.\nAccès évaluateur actif pour cette session."
            dialog.get_ok_button().disabled = true
        else:
            code.clear()
            status.text = "Invalid code / Code incorrect."
            code.grab_focus()
    dialog.confirmed.connect(verify)
    code.text_submitted.connect(func(_value: String): verify.call())
    dialog.add_button("Close / Fermer", true, "close")
    dialog.custom_action.connect(func(action: StringName):
        if action == &"close":
            dialog.hide()
    )
    dialog.visibility_changed.connect(func():
        if not dialog.visible:
            dialog.queue_free()
    )
    add_child(dialog)
    dialog.popup_centered()
    if PlayAccess.review_access_active():
        code.editable = false
        status.text = "Review access active: chapters 1–10."
        dialog.get_ok_button().disabled = true
    else:
        code.grab_focus()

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
    var cfg := ConfigFile.new()
    if cfg.load(SAVE)==OK and not PlayAccess.can_access_chapter(int(cfg.get_value("chapter", "index", 1))):
        PlayAccess.show_unlock(self)
        return
    var path:=Campaign.resume_path()
    if not path.is_empty() and not PlayAccess.can_access_chapter(8):
        PlayAccess.show_unlock(self)
        return
    if not path.is_empty() and ResourceLoader.exists(path):
        if get_tree().change_scene_to_file(path)==OK:return
    _launch(true)

func _launch(resume: bool) -> void:
    if not resume and not Campaign.archive_late_saves():
        var alert:=AcceptDialog.new()
        alert.dialog_text="Sauvegarde inaccessible. Ta partie a été conservée."
        add_child(alert)
        alert.popup_centered()
        return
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




func _cinema_gallery()->void:
    if is_instance_valid(options):return
    options=CanvasLayer.new()
    options.layer=40
    add_child(options)
    var shade:=ColorRect.new()
    shade.color=Color("#070e1bea")
    options.add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var margin:=MarginContainer.new()
    options.add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,26)
    var panel:=PanelContainer.new()
    margin.add_child(panel)
    var style:=StyleBoxFlat.new()
    style.bg_color=Color("#132643")
    style.border_color=Color("#55b9ed")
    style.set_border_width_all(2)
    style.set_corner_radius_all(16)
    style.content_margin_left=22
    style.content_margin_right=22
    style.content_margin_top=16
    style.content_margin_bottom=16
    panel.add_theme_stylebox_override("panel",style)
    var column:=VBoxContainer.new()
    column.add_theme_constant_override("separation",10)
    panel.add_child(column)
    var header:=HBoxContainer.new()
    column.add_child(header)
    var title:=Label.new()
    title.text="CINÉMATIQUES DÉBLOQUÉES"
    title.add_theme_font_size_override("font_size",29)
    title.add_theme_color_override("font_color",Color("#ffdd85"))
    title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close:=Button.new()
    close.text="Retour"
    close.custom_minimum_size=Vector2(152,54)
    header.add_child(close)
    close.pressed.connect(func():options.queue_free();options=null)
    var subtitle:=Label.new()
    subtitle.text="Termine un chapitre pour revoir son introduction, sa fin et ses libérations."
    subtitle.add_theme_font_size_override("font_size",19)
    column.add_child(subtitle)
    var scroll:=ScrollContainer.new()
    scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    column.add_child(scroll)
    var list:=VBoxContainer.new()
    list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation",8)
    scroll.add_child(list)
    for entry in Archive.read_catalogue():
        var row:=VBoxContainer.new()
        list.add_child(row)
        var label:=Label.new()
        label.text="Chapitre %02d — %s%s"%[entry.chapter,entry.name,"" if entry.completed else "  •  Verrouillé"]
        label.add_theme_font_size_override("font_size",22)
        label.add_theme_color_override("font_color",Color("#ffdf9a") if entry.completed else Color("#8fa2ba"))
        row.add_child(label)
        if not entry.completed:continue
        var buttons:=HFlowContainer.new()
        buttons.add_theme_constant_override("h_separation",8)
        buttons.add_theme_constant_override("v_separation",6)
        row.add_child(buttons)
        for f in entry.films:
            var b:=Button.new()
            b.text="▶  "+String(f.label)
            b.custom_minimum_size=Vector2(220,48)
            b.add_theme_font_size_override("font_size",18)
            buttons.add_child(b)
            var chapter_no:int=entry.chapter
            var event:String=f.event
            var subject:String=f.get("subject","")
            b.pressed.connect(func():Archive.start(self,chapter_no,event,subject))
