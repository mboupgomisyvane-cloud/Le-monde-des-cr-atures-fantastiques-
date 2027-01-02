extends SceneTree
func _initialize() -> void:
    call_deferred("_test")
func _test() -> void:
    var updater=root.get_node("Updater")
    var prefix: String=updater.RELEASE_PREFIX
    var filename:="Le-Monde-des-Creatures-Fantastiques-2.0.6-Personnel-arm64.apk"
    var example={"tag_name":"v2.0.6","draft":false,"prerelease":false,"assets":[{"name":filename,"browser_download_url":prefix+"v2.0.6/"+filename,"size":1000000,"digest":"sha256:"+"a".repeat(64)}]}
    var matches: Dictionary=updater.select_release(example,"2.0.5")
    assert(matches.version=="2.0.6" and matches.url==prefix+"v2.0.6/"+filename and matches.digest=="a".repeat(64))
    assert(updater.select_release(example,"2.0.6").is_empty())
    example.draft=true
    assert(updater.select_release(example,"2.0.5").is_empty())
    example.draft=false
    example.prerelease=true
    assert(updater.select_release(example,"2.0.5").is_empty())
    example.prerelease=false
    example.assets[0].browser_download_url="https://example.invalid/"+filename
    assert(updater.select_release(example,"2.0.5").is_empty())
    example.assets[0].name="Other-game.apk"
    example.assets[0].browser_download_url=prefix+"v2.0.6/Other-game.apk"
    assert(updater.select_release(example,"2.0.5").is_empty())
    assert(updater.is_newer("2.0.10","2.0.6") and not updater.is_newer("2.0.6","2.0.10"))
    print("UPDATE 2.0.5 TO 2.0.6 / SIGNED PERSONAL ASSET SELECTION / VERSION ORDER / UNTRUSTED URL REJECTION PASS")
    quit()
