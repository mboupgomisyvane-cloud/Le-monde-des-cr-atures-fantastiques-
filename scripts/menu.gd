extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const RELEASES_URL := "https://github.com/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases"
const LATEST_API := "https://api.github.com/repos/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/latest"
const SETTINGS_PATH := "user://settings.cfg"

var settings := ConfigFile.new()
var update_request: HTTPRequest
var update_status: Label
var update_button: Button
var auto_updates: CheckBox
var current_version := "1.0.0"

func _ready() -> void:
	_load_settings()
	_build_interface()
	if bool(settings.get_value("updates", "automatic", true)):
		_check_for_updates()

func _load_settings() -> void:
	settings.load(SETTINGS_PATH)

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#071326")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var glow := ColorRect.new()
	glow.color = Color(0.10, 0.30, 0.55, 0.22)
	glow.position = Vector2(0, 0)
	glow.size = Vector2(1280, 720)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(glow)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 18)
	root.offset_left = 90
	root.offset_right = -90
	root.offset_top = 30
	root.offset_bottom = -30
	add_child(root)

	var emblem := Label.new()
	emblem.text = "✦   ◈   ✦"
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.add_theme_font_size_override("font_size", 32)
	emblem.add_theme_color_override("font_color", Color("#65d9ff"))
	root.add_child(emblem)

	var title := Label.new()
	title.text = "LE MONDE DES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#d9edff"))
	root.add_child(title)

	var title_gold := Label.new()
	title_gold.text = "CRÉATURES FANTASTIQUES"
	title_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_gold.add_theme_font_size_override("font_size", 42)
	title_gold.add_theme_color_override("font_color", Color("#f4c96b"))
	root.add_child(title_gold)

	var subtitle := Label.new()
	subtitle.text = "Une aventure au-delà des mondes"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color("#a8c8e8"))
	root.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	root.add_child(spacer)

	var play := _make_button("JOUER", true)
	play.pressed.connect(_start_game)
	root.add_child(play)

	var resume := _make_button("CONTINUER", false)
	resume.pressed.connect(_continue_game)
	root.add_child(resume)

	var options := _make_button("RÉGLAGES", false)
	options.pressed.connect(_open_settings)
	root.add_child(options)

	var quit := _make_button("QUITTER", false)
	quit.pressed.connect(func(): get_tree().quit())
	root.add_child(quit)

	var footer := Label.new()
	footer.text = "VERSION " + current_version + "   •   CHAPITRE 1 : LA FORÊT DES MURMURES"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color("#7898b8"))
	root.add_child(footer)

func _make_button(caption: String, highlighted: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(300, 54)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color("#071326") if highlighted else Color("#e8f4ff"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#f0c66c") if highlighted else Color("#142b48")
	normal.border_color = Color("#ffe4a0") if highlighted else Color("#3d729d")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 35
	normal.content_margin_right = 35
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color("#ffe09a") if highlighted else Color("#20466d")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button

func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

func _continue_game() -> void:
	# La sauvegarde de progression sera branchée au système de sauvegarde.
	get_tree().change_scene_to_file(GAME_SCENE)

func _open_settings() -> void:
	var panel := AcceptDialog.new()
	panel.title = "Réglages"
	panel.dialog_text = "Personnalise les mises à jour du jeu."
	panel.min_size = Vector2i(430, 220)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	auto_updates = CheckBox.new()
	auto_updates.text = "Rechercher automatiquement les mises à jour"
	auto_updates.button_pressed = bool(settings.get_value("updates", "automatic", true))
	auto_updates.toggled.connect(_save_auto_updates)
	content.add_child(auto_updates)
	update_status = Label.new()
	update_status.text = "Les mises à jour seront signalées ici."
	update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(update_status)
	update_button = Button.new()
	update_button.text = "Vérifier maintenant"
	update_button.pressed.connect(_check_for_updates)
	content.add_child(update_button)
	var releases := LinkButton.new()
	releases.text = "Ouvrir la page des versions"
	releases.uri = RELEASES_URL
	content.add_child(releases)
	panel.add_child(content)
	add_child(panel)
	panel.popup_centered()

func _save_auto_updates(enabled: bool) -> void:
	settings.set_value("updates", "automatic", enabled)
	settings.save(SETTINGS_PATH)
	if enabled:
		_check_for_updates()
	else:
		if is_instance_valid(update_status):
			update_status.text = "Recherche automatique désactivée."

func _check_for_updates() -> void:
	if update_request == null:
		update_request = HTTPRequest.new()
		add_child(update_request)
		update_request.request_completed.connect(_on_update_response)
	if update_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var error := update_request.request(LATEST_API, ["User-Agent: Creatures-Fantastiques-Game"])
	if error != OK and is_instance_valid(update_status):
		update_status.text = "Impossible de vérifier les mises à jour pour le moment."

func _on_update_response(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not is_instance_valid(update_status):
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		update_status.text = "Aucune version publiée pour le moment, ou connexion indisponible."
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		update_status.text = "Réponse de mise à jour illisible."
		return
	var latest := str(parsed.get("tag_name", "")).trim_prefix("v")
	if latest != "" and latest != current_version:
		update_status.text = "Nouvelle version disponible : " + latest + ". Ouvre la page des versions pour la télécharger."
		if is_instance_valid(update_button):
			update_button.text = "Voir la nouvelle version"
			update_button.pressed.disconnect(_check_for_updates)
			update_button.pressed.connect(func(): OS.shell_open(RELEASES_URL))
	else:
		update_status.text = "Ton jeu est à jour."
