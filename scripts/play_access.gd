extends Node
## Separate commercial Play entitlement. The direct APK is always unrestricted.
## Purchases require signed Play receipts. Google Play reviewers can enter
## a dedicated high-entropy code, verified by hash, for the current session.
signal access_changed
const Receipt = preload("res://scripts/play_receipt.gd")
const CACHE := "user://play_purchase_receipt.cfg"
const INAPP := 0
const PURCHASED := 1
const PENDING := 2
var _receipt: Dictionary = {}
var _review_access := false
var _client
var _product_available := false
var _pending_ack: Dictionary = {}
var _status := "Connexion à Google Play nécessaire."
var _dialog: ConfirmationDialog
var _status_label: Label
var _restore_button: Button
var _dialog_paused_before := false
var _dialog_mouse_before := Input.MOUSE_MODE_VISIBLE

func is_play_distribution() -> bool:
    return OS.has_feature("google_play")

func _public_key() -> String:
    return str(ProjectSettings.get_setting("application/play_billing/public_key", ""))

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    if not is_play_distribution():
        return
    var cfg := ConfigFile.new()
    if cfg.load(CACHE) == OK:
        var cached: Dictionary = cfg.get_value("purchase", "receipt", {})
        if _is_valid(cached):
            _receipt = cached
    call_deferred("_connect_billing")

func can_access_chapter(chapter: int) -> bool:
    return chapter >= 1 and chapter <= 10 and (chapter == 1 or not is_play_distribution() or _review_access or _is_valid(_receipt))

func review_access_active() -> bool:
    return is_play_distribution() and _review_access

func has_review_access_option() -> bool:
    var digest := str(ProjectSettings.get_setting("application/play_review/code_sha256", ""))
    return is_play_distribution() and digest.length() == 64

func authorize_review(code: String) -> bool:
    if not has_review_access_option():
        return false
    var normalized := code.strip_edges()
    if normalized.length() != 40:
        return false
    var expected := str(ProjectSettings.get_setting("application/play_review/code_sha256", ""))
    if normalized.sha256_text() != expected:
        return false
    # Deliberately separate from billing: no fabricated receipt, no persistent
    # entitlement or personal data, and no price or product change.
    _review_access = true
    access_changed.emit()
    return true

func _is_valid(receipt: Dictionary) -> bool:
    return Receipt.verify(str(receipt.get("original_json", "")), str(receipt.get("signature", "")), _public_key())

func _connect_billing() -> void:
    if not is_play_distribution() or OS.get_name() != "Android":
        return
    if _client != null:
        if _client.is_ready():
            _client.query_purchases(INAPP)
            _client.query_product_details(PackedStringArray([Receipt.PRODUCT]), INAPP)
        else:
            _client.start_connection()
        return
    # Resolve the official addon at runtime so the regular APK has no dependency
    # on Play Billing and still parses without that addon installed.
    for entry in ProjectSettings.get_global_class_list():
        if entry.get("class", "") != "BillingClient":
            continue
        var script = load(str(entry.get("path", "")))
        if script == null:
            break
        _client = script.new()
        _client.connected.connect(_on_connected)
        _client.disconnected.connect(func(): _set_status("Google Play déconnecté. Réessaie."))
        _client.connect_error.connect(func(_code, _message): _set_status("Impossible de joindre Google Play. Réessaie."))
        _client.query_product_details_response.connect(_on_product_details)
        _client.query_purchases_response.connect(_on_query_purchases)
        _client.on_purchase_updated.connect(_on_purchase_updated)
        _client.acknowledge_purchase_response.connect(_on_acknowledged)
        _client.start_connection()
        return
    _set_status("Service d'achat indisponible dans cette version.")

func _on_connected() -> void:
    _client.query_purchases(INAPP)
    _client.query_product_details(PackedStringArray([Receipt.PRODUCT]), INAPP)

func _on_product_details(result: Dictionary) -> void:
    _product_available = false
    if _public_key().is_empty():
        _set_status("Achat non activé dans cette version de test.")
        return
    if int(result.get("response_code", -1)) == 0:
        for details in result.get("product_details", []):
            if str(details.get("product_id", "")) == Receipt.PRODUCT:
                _product_available = true
                break
    _set_status("Le prix local sera affiché dans Google Play." if _product_available else "Achat temporairement indisponible.")

func _process_purchase(purchase: Dictionary) -> bool:
    if Receipt.PRODUCT not in purchase.get("product_ids", PackedStringArray()) or str(purchase.get("package_name", "")) != Receipt.PACKAGE:
        return false
    if int(purchase.get("purchase_state", -1)) == PENDING:
        _set_status("Paiement en attente. Aucun contenu n'est débloqué.")
        return false
    if int(purchase.get("purchase_state", -1)) != PURCHASED or not _is_valid(purchase):
        return false
    var token := str(purchase.get("purchase_token", ""))
    var data = JSON.parse_string(str(purchase.get("original_json", "")))
    if token.is_empty() or token != str(data.get("purchaseToken", data.get("token", ""))):
        return false
    if bool(purchase.get("is_acknowledged", false)):
        _grant(purchase)
        return true
    if not _pending_ack.has(token):
        _pending_ack[token] = purchase
        _client.acknowledge_purchase(token)
    return true

func _on_query_purchases(result: Dictionary) -> void:
    if int(result.get("response_code", -1)) != 0:
        _set_status("Vérification indisponible. Réessaie.")
        return
    var found := false
    for purchase in result.get("purchases", []):
        if _process_purchase(purchase):
            found = true
    # A successful ownership query with no valid purchase revokes stale cached
    # access. Offline connection errors never erase a valid signed receipt.
    if not found:
        _receipt.clear()
        if FileAccess.file_exists(CACHE):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE))
        access_changed.emit()

func _on_purchase_updated(result: Dictionary) -> void:
    if int(result.get("response_code", -1)) == 0:
        for purchase in result.get("purchases", []):
            _process_purchase(purchase)
    elif int(result.get("response_code", -1)) == 1:
        _set_status("Achat annulé. Ton chapitre gratuit reste disponible.")
    elif int(result.get("response_code", -1)) == 7:
        _client.query_purchases(INAPP)
    else:
        _set_status("Achat non confirmé. Tu peux restaurer les achats.")

func _on_acknowledged(result: Dictionary) -> void:
    var token := str(result.get("token", ""))
    if not _pending_ack.has(token):
        return
    var purchase: Dictionary = _pending_ack[token]
    _pending_ack.erase(token)
    if int(result.get("response_code", -1)) == 0:
        _grant(purchase)
    else:
        _set_status("Achat reçu mais confirmation en attente. Réessaie la restauration.")

func _grant(purchase: Dictionary) -> void:
    if not _is_valid(purchase):
        return
    _receipt = {"original_json":str(purchase.original_json),"signature":str(purchase.signature)}
    var cfg := ConfigFile.new()
    cfg.set_value("purchase", "receipt", _receipt)
    cfg.save(CACHE)
    _set_status("Aventure complète débloquée.")
    access_changed.emit()
    if is_instance_valid(_dialog):
        _dialog.hide()

func _set_status(message: String) -> void:
    _status = message
    if is_instance_valid(_status_label):
        _status_label.text = L10n.display(message)
    if is_instance_valid(_dialog):
        _dialog.get_ok_button().disabled = not _product_available

func show_unlock(parent: Node) -> void:
    if not is_play_distribution() or can_access_chapter(2):
        return
    if is_instance_valid(_dialog):
        if not _dialog.visible:
            _show_dialog()
        return
    _dialog = ConfirmationDialog.new()
    _dialog.process_mode = Node.PROCESS_MODE_ALWAYS
    _dialog.title = L10n.display("Débloquer l'aventure")
    _dialog.dialog_text = L10n.display("Chapitre 1 gratuit • Chapitres 2 à 10 avec un achat unique.")
    _dialog.ok_button_text = L10n.display("Voir le prix et acheter")
    _dialog.cancel_button_text = L10n.display("Plus tard")
    _dialog.get_ok_button().disabled = not _product_available
    _dialog.dialog_hide_on_ok = false
    _status_label = Label.new()
    _status_label.text = L10n.display(_status)
    _status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _status_label.custom_minimum_size = Vector2(420, 42)
    _dialog.add_child(_status_label)
    _restore_button = _dialog.add_button(L10n.display("Restaurer"), true, "restore")
    _dialog.custom_action.connect(func(action): if action == "restore": _connect_billing())
    _dialog.confirmed.connect(func():
        if _client != null and _client.is_ready() and _product_available:
            var response: Dictionary = _client.purchase(Receipt.PRODUCT)
            if int(response.get("response_code", -1)) == 7:
                _client.query_purchases(INAPP)
            elif int(response.get("response_code", -1)) != 0:
                _set_status("L'achat n'a pas pu démarrer.")
    )
    _dialog.canceled.connect(_dialog.hide)
    _dialog.visibility_changed.connect(func():
        if is_instance_valid(_dialog) and not _dialog.visible:
            get_tree().paused = _dialog_paused_before
            Input.mouse_mode = _dialog_mouse_before
    )
    # The prompt belongs to the current scene and cannot survive its destruction.
    parent.add_child(_dialog)
    _show_dialog()
    _connect_billing()

func _show_dialog() -> void:
    _dialog_paused_before = get_tree().paused
    _dialog_mouse_before = Input.mouse_mode
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _dialog.popup_centered()

