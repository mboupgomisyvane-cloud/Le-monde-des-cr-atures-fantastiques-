extends Node
const ImmersionWords=preload("res://scripts/immersion_words.gd")
signal status_changed
signal update_available

const API := "https://api.github.com/repos/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/latest"
const CONFIG := "user://settings.cfg"
const RELEASE_PREFIX := "https://github.com/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/download/"
var config := ConfigFile.new()
var automatic := true
var status := "Pas encore vérifié"
var available_url := ""
var available_version := ""
var available_bytes := 0
var available_digest := ""
var current_version := "0.0.0"
var resume_game := false
var request: HTTPRequest
var checking := false
var download_id: int = -1
var ready_download_id: int = -1
var progress := -1
var last_check := ""
var timer: Timer
var bridge
var activity

## The Google Play export uses the custom feature "google_play".
## Never offer the direct APK installer from that distribution.
func is_play_distribution() -> bool:
    return OS.has_feature("google_play")

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    current_version = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
    config.load(CONFIG)
    if is_play_distribution():
        automatic = false
        status = "Mises à jour gérées par Google Play."
        return
    automatic = bool(config.get_value("updates", "automatic", true))
    last_check = str(config.get_value("updates", "last_check", "Jamais"))
    request = HTTPRequest.new()
    request.timeout = 25
    request.max_redirects = 8
    add_child(request)
    request.request_completed.connect(_checked)
    timer = Timer.new()
    timer.wait_time = 1800
    timer.timeout.connect(func(): if automatic: check())
    add_child(timer)
    timer.start()
    if OS.get_name() == "Android":
        call_deferred("_restore_download")
    if automatic and DisplayServer.get_name() != "headless":
        call_deferred("check")

# Android can return from the background long after the previous check.
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_RESUMED and automatic and is_node_ready() and not is_play_distribution() and DisplayServer.get_name() != "headless":
        call_deferred("check")

func set_automatic(value: bool) -> void:
    if is_play_distribution():
        return
    automatic = value
    config.set_value("updates", "automatic", value)
    config.save(CONFIG)
    if value:
        check()

func check() -> void:
    if is_play_distribution():
        return
    if checking or download_id >= 0 or request == null:
        return
    checking = true
    _status("Vérification en cours…")
    var err := request.request(API, ["User-Agent: Creatures-Fantastiques", "Accept: application/vnd.github+json", "X-GitHub-Api-Version: 2022-11-28", "Cache-Control: no-cache"])
    if err != OK:
        checking = false
        _status("Connexion indisponible. Réessaie plus tard.")

func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    checking = false
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        if code == 404:
            _status("Aucune version publiée. Réessaie plus tard.")
        elif code == 403 or code == 429:
            _status("Vérification impossible. Réessaie plus tard.")
        else:
            _status("Vérification impossible (HTTP %d). Réessaie." % code)
        return
    last_check = Time.get_datetime_string_from_system(false, true).replace("T", " ")
    config.set_value("updates", "last_check", last_check)
    config.save(CONFIG)
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not data is Dictionary:
        _status("Réponse de mise à jour illisible.")
        return
    var found := select_release(data, current_version)
    if found.is_empty():
        var published := str(data.get("tag_name", "")).trim_prefix("v")
        if not _numeric_version(published):
            _status("Réponse de mise à jour illisible.")
        elif not is_newer(published, current_version):
            available_url = ""
            available_version = ""
            available_bytes = 0
            available_digest = ""
            ready_download_id = -1
            progress = -1
            _status("Application à jour")
        else:
            _status("Nouvelle version détectée, mais aucun APK valide.")
        return
    if available_version != str(found.version):
        ready_download_id = -1
        progress = -1
    available_version = str(found.version)
    available_url = str(found.url)
    available_bytes = int(found.bytes)
    available_digest = str(found.digest)
    if ready_download_id >= 0:
        _status("APK vérifié — prêt à installer")
    else:
        _status("Nouvelle version disponible : " + available_version)
    update_available.emit()

func select_release(data: Dictionary, installed: String) -> Dictionary:
    var version := str(data.get("tag_name", "")).trim_prefix("v")
    if not is_newer(version, installed) or data.get("draft", false) or data.get("prerelease", false):
        return {}
    for asset in data.get("assets", []):
        var filename := str(asset.get("name", ""))
        var url := str(asset.get("browser_download_url", ""))
        var size := int(asset.get("size", 0))
        var digest := str(asset.get("digest", "")).trim_prefix("sha256:")
        # The direct channel only accepts the signed personal package names.
        var expected := "Le-Monde-des-Creatures-Fantastiques-" + version
        var direct_apk := filename == expected + "-Personnel-arm64.apk" or filename == expected + ".apk"
        if direct_apk and url == RELEASE_PREFIX + "v" + version + "/" + filename and size > 10000:
            return {"version": version, "url": url, "bytes": size, "digest": digest if digest.length() == 64 else ""}
    return {}

func _numeric_version(version: String) -> bool:
    var components := version.split(".")
    if components.size() != 3:
        return false
    for component in components:
        if not component.is_valid_int() or component.begins_with("-") or component.begins_with("+"):
            return false
    return true

func is_newer(new_version: String, old_version: String) -> bool:
    if not _numeric_version(new_version) or not _numeric_version(old_version):
        return false
    var a := new_version.split(".")
    var b := old_version.split(".")
    for i in range(3):
        if int(a[i]) != int(b[i]):
            return int(a[i]) > int(b[i])
    return false

func _status(value: String) -> void:
    status = value
    status_changed.emit()

func _native_ready() -> bool:
    if is_play_distribution():
        return false
    if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
        return false
    if bridge == null:
        bridge = JavaClassWrapper.wrap("org.creatures.update.UpdateBridge")
    if activity == null:
        activity = Engine.get_singleton("AndroidRuntime").getActivity()
    return bridge != null and activity != null

func _persist_download() -> void:
    config.set_value("pending_download", "id", download_id if download_id >= 0 else ready_download_id)
    config.set_value("pending_download", "version", available_version)
    config.set_value("pending_download", "url", available_url)
    config.set_value("pending_download", "bytes", available_bytes)
    config.set_value("pending_download", "digest", available_digest)
    config.save(CONFIG)

func _restore_download() -> void:
    if is_play_distribution():
        return
    var version := str(config.get_value("pending_download", "version", ""))
    var id := int(config.get_value("pending_download", "id", -1))
    var url := str(config.get_value("pending_download", "url", ""))
    if id < 0 or not is_newer(version, current_version) or not url.begins_with(RELEASE_PREFIX + "v" + version + "/") or not _native_ready():
        return
    available_version = version
    available_url = url
    available_bytes = int(config.get_value("pending_download", "bytes", 0))
    available_digest = str(config.get_value("pending_download", "digest", ""))
    download_id = id
    progress = 0
    _status("Reprise du téléchargement…")
    _poll_download(false)

func open_browser_download() -> void:
    if is_play_distribution():
        return
    if available_url.begins_with(RELEASE_PREFIX):
        var err := OS.shell_open(available_url)
        if err == OK:
            _status("Téléchargement ouvert dans le navigateur.")
        else:
            _status("Impossible d’ouvrir le navigateur.")

func install() -> void:
    if is_play_distribution():
        return
    if available_url == "" or download_id >= 0:
        return
    if not _native_ready():
        _status("Téléchargement natif indisponible. Utilise le bouton navigateur.")
        return
    if ready_download_id >= 0:
        _open_installer()
        return
    var answer := str(bridge.start(activity, available_url, available_version))
    if not answer.begins_with("OK|"):
        _status("Téléchargement impossible : " + answer.trim_prefix("ERROR|"))
        return
    download_id = int(answer.get_slice("|", 1))
    progress = 0
    _persist_download()
    _status("Téléchargement : 0 %")
    _poll_download(true)

func _poll_download(open_when_ready: bool) -> void:
    var poll_id := download_id
    while download_id >= 0 and download_id == poll_id:
        await get_tree().create_timer(0.65, true).timeout
        if download_id != poll_id:
            return
        var result := str(bridge.poll(activity, poll_id, available_version, available_bytes, available_digest))
        var state := result.get_slice("|", 0)
        var detail := result.get_slice("|", 1)
        match state:
            "READY":
                ready_download_id = poll_id
                download_id = -1
                progress = 100
                _persist_download()
                _status("APK vérifié — prêt à installer")
                if open_when_ready:
                    _open_installer()
                return
            "VERIFY":
                progress = 100
                _status("Vérification du fichier, de la version et de la signature…")
            "PROGRESS":
                progress = clampi(int(detail), 0, 99)
                _status("Téléchargement : %d %%" % progress)
            "WAIT":
                _status("Téléchargement en attente du réseau…")
            _:
                download_id = -1
                progress = -1
                _persist_download()
                _status("Échec : " + detail + ". Réessaie ou utilise le navigateur.")
                return

func cancel_download() -> void:
    if is_play_distribution():
        return
    if download_id >= 0 and _native_ready():
        bridge.cancel(activity, download_id)
        download_id = -1
        progress = -1
        _persist_download()
        _status("Téléchargement annulé. Tu peux réessayer.")

func _open_installer() -> void:
    if is_play_distribution():
        return
    var result := str(bridge.install(activity, ready_download_id))
    if result == "PERMISSION":
        _status("Autorise les installations pour le jeu, reviens puis appuie sur Installer.")
    elif result == "OPENED":
        _status("Confirme la mise à jour dans l’installateur Android.")
    else:
        _status("Installateur indisponible : " + result.trim_prefix("ERROR|") + ". Utilise le navigateur.")

func show_settings(parent: Node) -> void:
    var overlay := CanvasLayer.new()
    overlay.layer = 30
    overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    parent.add_child(overlay)
    var was_paused := get_tree().paused
    get_tree().paused = true
    var previous_mouse := Input.mouse_mode
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var backdrop := ColorRect.new()
    backdrop.color = Color(0.015, 0.035, 0.09, 0.96)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.add_child(backdrop)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(680, 610)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#10284b")
    style.border_color = Color("#49aef5")
    style.set_border_width_all(3)
    style.set_corner_radius_all(14)
    style.content_margin_left = 30
    style.content_margin_right = 30
    style.content_margin_top = 25
    style.content_margin_bottom = 25
    panel.add_theme_stylebox_override("panel", style)
    center.add_child(panel)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    scroll.custom_minimum_size=Vector2(610,550)
    panel.add_child(scroll)
    var box := VBoxContainer.new()
    box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 8)
    scroll.add_child(box)
    var title := Label.new()
    title.text = L10n.display("RÉGLAGES")
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 32)
    title.add_theme_color_override("font_color", Color("#f4cd70"))
    box.add_child(title)
    var version := Label.new()
    version.text = L10n.display("Version actuelle : " + current_version)
    version.add_theme_font_size_override("font_size", 23)
    box.add_child(version)
    var last := Label.new()
    last.text = L10n.display("Dernière vérification : " + last_check)
    last.add_theme_color_override("font_color", Color("#b7d5e8"))
    last.visible = not is_play_distribution()
    box.add_child(last)
    var toggle := CheckButton.new()
    toggle.text = L10n.display("Mise à jour automatique")
    toggle.button_pressed = automatic
    toggle.toggled.connect(set_automatic)
    toggle.custom_minimum_size.y = 46
    toggle.add_theme_font_size_override("font_size", 21)
    toggle.visible = not is_play_distribution()
    box.add_child(toggle)
    var label := Label.new()
    label.text = L10n.display(status)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.custom_minimum_size = Vector2(610, 56)
    label.add_theme_font_size_override("font_size", 21)
    box.add_child(label)
    var bar := ProgressBar.new()
    bar.custom_minimum_size.y = 25
    bar.value = max(0, progress)
    bar.visible = progress >= 0
    box.add_child(bar)
    var verify := Button.new()
    verify.text = L10n.display("Vérifier les mises à jour")
    verify.custom_minimum_size.y = 54
    verify.pressed.connect(check)
    verify.visible = not is_play_distribution()
    box.add_child(verify)
    var download := Button.new()
    download.text = L10n.display("Installer la mise à jour" if ready_download_id >= 0 else "Télécharger et installer")
    download.custom_minimum_size.y = 54
    download.visible = available_url != ""
    download.disabled = download_id >= 0
    download.pressed.connect(install)
    box.add_child(download)
    var browser := Button.new()
    browser.text = L10n.display("Télécharger via le navigateur")
    browser.custom_minimum_size.y = 46
    browser.visible = available_url != ""
    browser.pressed.connect(open_browser_download)
    box.add_child(browser)
    var cancel := Button.new()
    cancel.text = L10n.display("Annuler le téléchargement")
    cancel.custom_minimum_size.y = 42
    cancel.visible = download_id >= 0
    cancel.pressed.connect(cancel_download)
    box.add_child(cancel)
    var audio_settings := Button.new()
    audio_settings.text = AudioDirector.audio_label(0)
    audio_settings.custom_minimum_size.y = 48
    audio_settings.pressed.connect(func(): AudioDirector.show_settings(overlay))
    box.add_child(audio_settings)
    var save_exit := Button.new()
    save_exit.name="SaveAndQuit"
    save_exit.text=ImmersionWords.label(L10n.language,0)
    save_exit.add_theme_font_override("font",L10n.font())
    save_exit.custom_minimum_size.y=54
    save_exit.visible=parent.has_method("save_and_quit")
    save_exit.disabled=save_exit.visible and not parent.can_save_and_quit()
    box.add_child(save_exit)
    var close := Button.new()
    close.text = L10n.display("Retour")
    close.custom_minimum_size.y = 54
    box.add_child(close)
    if is_play_distribution():
        close.grab_focus()
    var refresh := func():
        if is_instance_valid(label):
            label.text = L10n.display(status)
            last.text = L10n.display("Dernière vérification : " + last_check)
            bar.visible = progress >= 0
            bar.value = max(0, progress)
            browser.visible = available_url != ""
            browser.disabled = download_id >= 0
            cancel.visible = download_id >= 0
            verify.disabled = checking or download_id >= 0
            download.visible = available_url != ""
            download.disabled = download_id >= 0
            download.text = L10n.display("Installer la mise à jour" if ready_download_id >= 0 else "Télécharger et installer")
    status_changed.connect(refresh)
    overlay.tree_exited.connect(func():
        if status_changed.is_connected(refresh):status_changed.disconnect(refresh))
    save_exit.pressed.connect(func():
        if not parent.save_and_quit():
            label.text=ImmersionWords.label(L10n.language,1)
            return
        if status_changed.is_connected(refresh):status_changed.disconnect(refresh)
        save_exit.disabled=true
        parent.set_process(false)
        parent.set_physics_process(false)
        resume_game=true
        get_tree().paused=false
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        get_tree().call_deferred("change_scene_to_file","res://scenes/menu.tscn"))
    close.pressed.connect(func():
        if status_changed.is_connected(refresh):
            status_changed.disconnect(refresh)
        overlay.queue_free()
        get_tree().paused = was_paused
        Input.mouse_mode = previous_mouse)


