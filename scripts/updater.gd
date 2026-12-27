extends Node
signal status_changed
signal update_available

const API := "https://api.github.com/repos/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/latest"
const CONFIG := "user://settings.cfg"
const MIME := "application/vnd.android.package-archive"
var config := ConfigFile.new()
var automatic := true
var status := "Pas encore vérifié"
var available_url := ""
var available_version := ""
var current_version := "1.1.0"
var resume_game := false
var request: HTTPRequest
var checking := false
var download_id: int = -1
var ready_download_id: int = -1
var manager
var timer: Timer

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    current_version = str(ProjectSettings.get_setting("application/config/version", "1.1.0"))
    config.load(CONFIG)
    automatic = bool(config.get_value("updates", "automatic", true))
    request = HTTPRequest.new()
    request.timeout = 20
    add_child(request)
    request.request_completed.connect(_checked)
    timer = Timer.new()
    timer.wait_time = 1800
    timer.timeout.connect(func(): if automatic: check())
    add_child(timer)
    timer.start()
    if automatic and not DisplayServer.get_name() == "headless":
        call_deferred("check")

func set_automatic(value: bool) -> void:
    automatic = value
    config.set_value("updates", "automatic", value)
    config.save(CONFIG)
    if value:
        check()

func check() -> void:
    if checking or download_id >= 0:
        return
    checking = true
    available_url = ""
    _status("Vérification en cours…")
    var err := request.request(API, ["User-Agent: Creatures-Fantastiques", "Accept: application/vnd.github+json"])
    if err != OK:
        checking = false
        _status("Connexion indisponible. Réessaie plus tard.")

func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    checking = false
    if code == 404:
        _status("Aucune version publiée pour le moment.")
        return
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        _status("Impossible de vérifier les mises à jour.")
        return
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not data is Dictionary:
        _status("Réponse de mise à jour illisible.")
        return
    available_version = str(data.get("tag_name", "")).trim_prefix("v")
    if not is_newer(available_version, current_version):
        _status("Application à jour")
        return
    for asset in data.get("assets", []):
        var filename := str(asset.get("name", ""))
        var url := str(asset.get("browser_download_url", ""))
        if filename.ends_with(".apk") and url.begins_with("https://github.com/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/download/"):
            available_url = url
            _status("Nouvelle version disponible : " + available_version)
            update_available.emit()
            return
    _status("Nouvelle version détectée, mais aucun APK n’est joint.")

func is_newer(new_version: String, old_version: String) -> bool:
    if not new_version.is_valid_float() and not new_version.contains("."):
        return false
    var a := new_version.split(".")
    var b := old_version.split(".")
    for i in range(maxi(a.size(), b.size())):
        var x := int(a[i]) if i < a.size() else 0
        var y := int(b[i]) if i < b.size() else 0
        if x != y:
            return x > y
    return false

func _status(value: String) -> void:
    status = value
    status_changed.emit()

func install() -> void:
    if available_url == "" or download_id >= 0:
        return
    if ready_download_id >= 0 and manager != null:
        var ready_uri = manager.getUriForDownloadedFile(ready_download_id)
        if ready_uri != null:
            _open_installer(ready_uri)
            return
        ready_download_id = -1
    if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
        OS.shell_open(available_url)
        return
    var runtime = Engine.get_singleton("AndroidRuntime")
    var activity = runtime.getActivity()
    var Uri = JavaClassWrapper.wrap("android.net.Uri")
    var Request = JavaClassWrapper.wrap("android.app.DownloadManager$Request")
    if activity == null or Request == null or Uri == null:
        _status("Installateur Android indisponible.")
        return
    manager = activity.getSystemService("download")
    var job = Request.Request(Uri.parse(available_url))
    job.setTitle("Créatures fantastiques " + available_version)
    job.setMimeType(MIME)
    job.setNotificationVisibility(1)
    download_id = manager.enqueue(job)
    if JavaClassWrapper.get_exception() != null or download_id < 0:
        download_id = -1
        _status("Le téléchargement n’a pas démarré.")
        return
    _status("Téléchargement : 0 %")
    _poll_download()

func _poll_download() -> void:
    while download_id >= 0 and is_instance_valid(request):
        await get_tree().create_timer(0.75, true).timeout
        var Query = JavaClassWrapper.wrap("android.app.DownloadManager$Query")
        var q = Query.Query()
        q.setFilterById(PackedInt64Array([download_id]))
        var cursor = manager.query(q)
        if cursor == null:
            _status("Téléchargement introuvable.")
            download_id = -1
            return
        if cursor.moveToFirst():
            var state = cursor.getInt(cursor.getColumnIndex("status"))
            var loaded = cursor.getLong(cursor.getColumnIndex("bytes_so_far"))
            var full = cursor.getLong(cursor.getColumnIndex("total_size"))
            cursor.close()
            if state == 8:
                var uri = manager.getUriForDownloadedFile(download_id)
                ready_download_id = download_id
                download_id = -1
                if uri == null or full <= 0 or loaded != full:
                    _status("Le téléchargement est incomplet.")
                    return
                _status("Mise à jour prête à être installée")
                _open_installer(uri)
                return
            if state == 16:
                download_id = -1
                _status("Téléchargement échoué.")
                return
            if full > 0:
                _status("Téléchargement : %d %%" % int(100.0 * float(loaded) / float(full)))
        else:
            cursor.close()
            download_id = -1
            _status("Téléchargement introuvable.")
            return

func _open_installer(uri) -> void:
    var activity = Engine.get_singleton("AndroidRuntime").getActivity()
    var Intent = JavaClassWrapper.wrap("android.content.Intent")
    var Uri = JavaClassWrapper.wrap("android.net.Uri")
    var BuildVersion = JavaClassWrapper.wrap("android.os.Build$VERSION")
    if BuildVersion.SDK_INT >= 26 and not activity.getPackageManager().canRequestPackageInstalls():
        _status("Autorise cette application à installer les mises à jour, puis reviens ici.")
        var settings_intent = Intent.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", Uri.parse("package:" + str(activity.getPackageName())))
        activity.startActivity(settings_intent)
        return
    var intent = Intent.Intent("android.intent.action.VIEW")
    intent.setDataAndType(uri, MIME)
    intent.addFlags(1)
    activity.startActivity(intent)
    if JavaClassWrapper.get_exception() != null:
        _status("Android demande d’autoriser l’installation. Ouvre l’APK dans les téléchargements.")
        var settings_intent = Intent.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", Uri.parse("package:" + str(activity.getPackageName())))
        activity.startActivity(settings_intent)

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
    panel.custom_minimum_size = Vector2(580, 420)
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
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 13)
    panel.add_child(box)
    var title := Label.new()
    title.text = "RÉGLAGES"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 32)
    title.add_theme_color_override("font_color", Color("#f4cd70"))
    box.add_child(title)
    var version := Label.new()
    version.text = "Version actuelle : " + current_version
    version.add_theme_font_size_override("font_size", 23)
    box.add_child(version)
    var toggle := CheckButton.new()
    toggle.text = "Mise à jour automatique"
    toggle.button_pressed = automatic
    toggle.toggled.connect(set_automatic)
    toggle.custom_minimum_size.y = 46
    toggle.add_theme_font_size_override("font_size", 21)
    box.add_child(toggle)
    var label := Label.new()
    label.text = status
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.custom_minimum_size = Vector2(510, 52)
    label.add_theme_font_size_override("font_size", 22)
    box.add_child(label)
    var verify := Button.new()
    verify.text = "Vérifier les mises à jour"
    verify.custom_minimum_size.y = 54
    verify.pressed.connect(check)
    box.add_child(verify)
    var download := Button.new()
    download.text = "Installer la mise à jour" if ready_download_id >= 0 else "Télécharger et installer"
    download.custom_minimum_size.y = 54
    download.visible = available_url != ""
    download.disabled = download_id >= 0
    download.pressed.connect(install)
    box.add_child(download)
    var close := Button.new()
    close.text = "Retour"
    close.custom_minimum_size.y = 54
    box.add_child(close)
    var refresh := func():
        if is_instance_valid(label):
            label.text = status
            download.visible = available_url != ""
            download.disabled = download_id >= 0
            download.text = "Installer la mise à jour" if ready_download_id >= 0 else "Télécharger et installer"
    status_changed.connect(refresh)
    close.pressed.connect(func():
        status_changed.disconnect(refresh)
        overlay.queue_free()
        get_tree().paused = was_paused
        Input.mouse_mode = previous_mouse)
