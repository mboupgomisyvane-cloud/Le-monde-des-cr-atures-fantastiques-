extends Node
## Only presentation strings are localized. Save IDs, node names, chapter indices,
## purchase SKUs and source dialogue keys never depend on the language.
signal language_changed(code: String)
const LANG_CODES := ["fr","en","es","ja","zh","ko","pt","de","ar"]
const LANG_NAMES := {"fr":"Français","en":"English","es":"Español","ja":"日本語","zh":"简体中文","ko":"한국어","pt":"Português","de":"Deutsch","ar":"العربية"}
const PREFS := "user://language.cfg"
const CATALOG := "res://assets/i18n/catalog.json"
const MAX_CACHE := 2500
var language := "fr"
var ready_catalog := false
var _source: Dictionary = {}
var _by_text: Dictionary = {}
var _by_fold: Dictionary = {}
var _languages: Dictionary = {}
var _active: Dictionary = {}
var _cache: Dictionary = {}
var _templates: Array[Dictionary] = []
var _fragments: Array[Dictionary] = []
var _format := RegEx.new()
var _font: Font
var _fallback_fonts: Array[Font] = []
var _translation: Translation

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _format.compile("%(?:[-+0 ]?\\d*(?:\\.\\d+)?[diouxXeEfFgGsc%]|%)")
    _load_catalog()
    var cfg := ConfigFile.new()
    var preferred := OS.get_locale_language()
    if cfg.load(PREFS) == OK:
        preferred = str(cfg.get_value("localization", "language", preferred))
    if not LANG_CODES.has(preferred):
        preferred = "fr"
    set_language(preferred, false)

func _load_catalog() -> void:
    if not FileAccess.file_exists(CATALOG):
        push_warning("Localization catalogue missing. French source remains usable.")
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
    if not parsed is Dictionary or int(parsed.get("schema",0)) != 1:
        push_error("Invalid localization catalogue")
        return
    _source = parsed.get("source",{})
    _languages = parsed.get("translations",{})
    for key in _source:
        var source := String(_source[key])
        _by_text[source] = key
        _by_fold[source.to_lower()] = key
    ready_catalog = not _source.is_empty()
    for code in LANG_CODES:
        if code != "fr" and (_languages.get(code,{}) as Dictionary).size() != _source.size():
            ready_catalog = false
    if not ready_catalog:
        push_error("Incomplete localization catalogue")

func language_name(code: String = "") -> String:
    return str(LANG_NAMES.get(language if code.is_empty() else code, "Français"))

func is_rtl() -> bool:
    return language == "ar"

func set_language(code: String, persist: bool = true) -> bool:
    if not LANG_CODES.has(code):
        return false
    if code != "fr" and not ready_catalog:
        return false
    if persist:
        var cfg := ConfigFile.new()
        cfg.load(PREFS)
        cfg.set_value("localization", "language", code)
        if cfg.save(PREFS) != OK:
            return false
    language = code
    _active = _languages.get(code,{}) if code != "fr" else _source
    _cache.clear()
    # Stable keys also available to regular Godot TranslationServer users.
    if _translation != null:
        TranslationServer.remove_translation(_translation)
    _translation = Translation.new()
    _translation.locale = code
    for key in _source:
        _translation.add_message(StringName("CF_"+str(key)),str(_active.get(key,_source[key])))
    TranslationServer.add_translation(_translation)
    TranslationServer.set_locale(code)
    _build_matchers()
    _apply_fonts()
    language_changed.emit(code)
    return true

func _apply_fonts() -> void:
    # Noto font subsets are produced from the complete nine-language catalogue
    # at build time. The native fallback remains available on editor-only runs.
    _fallback_fonts.clear()
    var primary_path := "res://assets/i18n/fonts/latin.ttf"
    var locale_fonts := {"ar":"arabic.ttf","ja":"japanese.otf","zh":"chinese.otf","ko":"korean.otf"}
    if locale_fonts.has(language):
        primary_path = "res://assets/i18n/fonts/"+str(locale_fonts[language])
    if not ResourceLoader.exists(primary_path):
        _font = ThemeDB.fallback_font
        return
    var primary := load(primary_path) as Font
    if primary == null:
        return
    for filename in ["latin.ttf","arabic.ttf","japanese.otf","chinese.otf","korean.otf"]:
        var path: String = "res://assets/i18n/fonts/"+filename
        if path != primary_path and ResourceLoader.exists(path):
            var fallback := load(path) as Font
            if fallback != null:
                _fallback_fonts.append(fallback)
    var font := FontVariation.new()
    font.base_font = primary
    font.fallbacks = _fallback_fonts
    _font = font
    ThemeDB.fallback_font = font

func font() -> Font:
    return _font if _font != null else ThemeDB.fallback_font

func voice_ids() -> PackedStringArray:
    if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        return PackedStringArray()
    var voices := DisplayServer.tts_get_voices_for_language(language)
    if voices.is_empty():
        var variants := {"fr":"fr-FR","en":"en-US","es":"es-ES","ja":"ja-JP","zh":"zh-CN","ko":"ko-KR","pt":"pt-BR","de":"de-DE","ar":"ar-SA"}
        voices = DisplayServer.tts_get_voices_for_language(str(variants[language]))
    return voices

func t(value: Variant) -> String:
    var raw := str(value)
    if language == "fr" or raw.is_empty():
        return raw
    if _by_text.has(raw):
        return str(_active.get(_by_text[raw],raw))
    var folded := raw.to_lower()
    if _by_fold.has(folded):
        var result := str(_active.get(_by_fold[folded],raw))
        if raw == raw.to_upper() and raw != raw.to_lower():
            return result.to_upper()
        return result
    return raw

func _escape(value: String) -> String:
    var escaped := ""
    for c in value:
        if c in "\\.^$|?*+()[]{}":
            escaped += "\\"
        escaped += c
    return escaped

func _build_matchers() -> void:
    _templates.clear()
    _fragments.clear()
    if language == "fr":
        return
    var phrases: Array[String] = []
    for key in _source:
        var text := String(_source[key])
        var hits := _format.search_all(text)
        if not hits.is_empty():
            var pattern := "^"
            var begin := 0
            var prefix: String = text.substr(0,hits[0].get_start())
            var kinds: Array[String] = []
            for hit in hits:
                pattern += _escape(text.substr(begin,hit.get_start()-begin))
                var token := hit.get_string()
                if token == "%%":
                    pattern += "%"
                elif token.ends_with("s") or token.ends_with("c"):
                    pattern += "(.*?)"
                    kinds.append("text")
                else:
                    pattern += "(-?[0-9]+(?:[.,][0-9]+)?)"
                    kinds.append("number")
                begin = hit.get_end()
            pattern += _escape(text.substr(begin))+"$"
            var regex := RegEx.new()
            if regex.compile(pattern) == OK:
                _templates.append({"prefix":prefix,"regex":regex,"key":key,"kinds":kinds})
        elif text.strip_edges().length() >= 3 and text.length() <= 150 and text != str(_active.get(key,text)) and not text.contains("\n"):
            if text.contains(" ") or text.contains("é") or text.contains("É") or text.contains("à") or text.contains("ç") or text == text.to_upper() or text[0] == text[0].to_upper():
                phrases.append(text)
    phrases.sort_custom(func(a: String,b: String): return a.length()>b.length())
    # Compact regex groups prevent the PCRE size limit with several hundred phrases.
    for start in range(0,phrases.size(),120):
        var options := PackedStringArray()
        for i in range(start,mini(start+120,phrases.size())):
            var phrase := phrases[i]
            # Keep whitespace and punctuation if present; never match a word inside another word.
            options.append(_escape(phrase))
        if options.is_empty():
            continue
        var regex := RegEx.new()
        if regex.compile("(?i)(?<![\\p{L}\\p{N}_])(?:"+"|".join(options)+")(?![\\p{L}\\p{N}_])") == OK:
            _fragments.append({"regex":regex})

func _fill_template(template: String, values: Array[String]) -> String:
    var output := ""
    var begin := 0
    var index := 0
    for hit in _format.search_all(template):
        output += template.substr(begin,hit.get_start()-begin)
        if hit.get_string() == "%%":
            output += "%"
        else:
            if index >= values.size():
                return ""
            output += values[index]
            index += 1
        begin = hit.get_end()
    if index != values.size():
        return ""
    return output+template.substr(begin)

func display(value: Variant) -> String:
    var raw := str(value)
    if language == "fr" or raw.is_empty():
        return raw
    if _cache.has(raw):
        return str(_cache[raw])
    var exact := t(raw)
    if exact != raw:
        return _remember(raw,exact)
    # Translate formatted strings without altering runtime numbers and names.
    for item in _templates:
        if not str(item.prefix).is_empty() and not raw.begins_with(str(item.prefix)):
            continue
        var match_result: RegExMatch = item.regex.search(raw)
        if match_result == null:
            continue
        var args: Array[String] = []
        var kinds: Array = item.kinds
        for i in range(kinds.size()):
            var arg := match_result.get_string(i+1)
            args.append(display(arg) if kinds[i] == "text" and arg != raw else arg)
        var output := _fill_template(str(_active.get(item.key,_source[item.key])),args)
        if not output.is_empty():
            return _remember(raw,output)
    # A few legacy HUD strings are assembled from separate phrases. Translate
    # exact source spans once, not the identifiers or numbers between them.
    var matches: Array[Dictionary] = []
    for item in _fragments:
        for hit in item.regex.search_all(raw):
            var translated := t(hit.get_string())
            if translated != hit.get_string():
                matches.append({"start":hit.get_start(),"end":hit.get_end(),"value":translated})
    matches.sort_custom(func(a: Dictionary,b: Dictionary):return a.start<b.start or (a.start==b.start and a.end>b.end))
    var output := ""
    var cursor := 0
    for hit in matches:
        if int(hit.start)<cursor:
            continue
        output += raw.substr(cursor,int(hit.start)-cursor)+str(hit.value)
        cursor = int(hit.end)
    output += raw.substr(cursor)
    return _remember(raw,output)

func _remember(raw: String, translated: String) -> String:
    if _cache.size() >= MAX_CACHE:
        _cache.clear()
    _cache[raw] = translated
    return translated

func fallback_speech(raw: String) -> AudioStream:
    if language == "fr":
        return null
    var path := "res://assets/dialogues/"+language+"/fallback_"+raw.md5_text()+".ogg"
    if ResourceLoader.exists(path):
        return load(path) as AudioStream
    return null
