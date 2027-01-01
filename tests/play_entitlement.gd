extends SceneTree
# Run only under an isolated XDG_DATA_HOME. Synthetic key/receipt; no real charge.
const Receipt=preload("res://scripts/play_receipt.gd")
class TestPlayAccess extends "res://scripts/play_access.gd":
    func is_play_distribution() -> bool:
        return true
func _initialize():
    call_deferred("_test")
func _test():
    var direct = root.get_node("PlayAccess")
    assert(direct.can_access_chapter(1) and direct.can_access_chapter(10))
    var u = TestPlayAccess.new()
    root.add_child(u)
    assert(u.can_access_chapter(1) and not u.can_access_chapter(2) and not u.can_access_chapter(10))
    var crypto = Crypto.new()
    var key = crypto.generate_rsa(2048)
    var pub = key.save_to_string(true).replace("-----BEGIN PUBLIC KEY-----","").replace("-----END PUBLIC KEY-----","").strip_edges()
    ProjectSettings.set_setting("application/play_billing/public_key", pub)
    var original = '{"packageName":"org.godotengine.creatures","productId":"unlock_full_adventure","purchaseState":0,"purchaseToken":"local-test-token"}'
    var hash = HashingContext.new()
    hash.start(HashingContext.HASH_SHA1)
    hash.update(original.to_utf8_buffer())
    var signature = Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA1,hash.finish(),key))
    assert(Receipt.verify(original,signature,pub))
    assert(not Receipt.verify(original.replace("local-test-token","forged"),signature,pub))
    assert(not Receipt.verify(original,signature,""))
    assert(not Receipt.verify(original.replace('"purchaseState":0','"purchaseState":2'),signature,pub))
    var parent = Control.new()
    root.add_child(parent)
    u.show_unlock(parent)
    assert(paused and u._dialog.visible)
    u._dialog.hide()
    assert(not paused)
    u._grant({"original_json":original,"signature":signature})
    assert(u.can_access_chapter(10))
    u._on_query_purchases({"response_code":0, "purchases":[]})
    assert(not u.can_access_chapter(2))
    var test_code := "0123456789abcdef0123456789abcdef01234567"
    ProjectSettings.set_setting("application/play_review/code_sha256", test_code.sha256_text())
    assert(u.has_review_access_option())
    assert(not u.authorize_review("wrong") and not u.can_access_chapter(10))
    assert(not u.authorize_review("1" + test_code.substr(1)) and not u.can_access_chapter(2))
    assert(u.authorize_review(test_code) and u.review_access_active())
    for chapter in range(1,11):
        assert(u.can_access_chapter(chapter))
    assert(not u.can_access_chapter(0) and not u.can_access_chapter(11))
    assert(u._receipt.is_empty())
    var fresh = TestPlayAccess.new()
    root.add_child(fresh)
    assert(not fresh.review_access_active() and not fresh.can_access_chapter(2))
    assert(not direct.has_review_access_option())
    print("REVIEW CODE / INVALID / SESSION ONLY / BILLING ISOLATION / PASS")
    print("LOCK / SIGNED RECEIPT / TAMPER / RESTORE / REVOKE / DIALOG / DIRECT PASS")
    quit()
