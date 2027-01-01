extends RefCounted
## Verification of the signed Play receipt, not a local unlock flag.
const PACKAGE := "org.godotengine.creatures"
const PRODUCT := "unlock_full_adventure"

static func verify(original_json: String, signature_b64: String, public_key_b64: String) -> bool:
    if original_json.is_empty() or signature_b64.is_empty() or public_key_b64.is_empty():
        return false
    var payload = JSON.parse_string(original_json)
    if not payload is Dictionary:
        return false
    if str(payload.get("packageName", "")) != PACKAGE or str(payload.get("productId", "")) != PRODUCT:
        return false
    # The signed Android purchase JSON has state 0 for purchased; pending and
    # cancelled states must never unlock the game. A nonempty token is mandatory.
    if int(payload.get("purchaseState", -1)) != 0 or str(payload.get("purchaseToken", payload.get("token", ""))).is_empty():
        return false
    var key := CryptoKey.new()
    var pem := "-----BEGIN PUBLIC KEY-----\n" + public_key_b64.strip_edges() + "\n-----END PUBLIC KEY-----\n"
    if key.load_from_string(pem, true) != OK:
        return false
    var hash := HashingContext.new()
    if hash.start(HashingContext.HASH_SHA1) != OK:
        return false
    if hash.update(original_json.to_utf8_buffer()) != OK:
        return false
    var signature := Marshalls.base64_to_raw(signature_b64)
    if signature.is_empty():
        return false
    return Crypto.new().verify(HashingContext.HASH_SHA1, hash.finish(), signature, key)
