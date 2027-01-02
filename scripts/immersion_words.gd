extends RefCounted
# Per chapter: 0–1 rescue phase, 2–3 last confrontation, 4–5 after victory.
const LANGS=["fr","en","es","ja","zh","ko","ar","pt","de"]
const ROOT="res://assets/sfx209/npc/"
static func catalogue()->Dictionary:
    var file:=FileAccess.open("res://assets/sfx209/chatter.json",FileAccess.READ)
    if file==null:return {}
    var data:Variant=JSON.parse_string(file.get_as_text())
    return data if data is Dictionary else {}
static func label(lang:String,index:int)->String:
    var ui={
        "fr":["Sauvegarder et quitter","Sauvegarde impossible. Réessaie.","Réglages"],
        "en":["Save and quit","Could not save. Try again.","Settings"],
        "es":["Guardar y salir","No se pudo guardar. Inténtalo de nuevo.","Ajustes"],
        "ja":["セーブして終了","セーブできませんでした。もう一度お試しください。","設定"],
        "zh":["保存并退出","无法保存，请重试。","设置"],
        "ko":["저장하고 나가기","저장하지 못했습니다. 다시 시도하세요.","설정"],
        "ar":["حفظ وخروج","تعذر الحفظ. حاول مجددًا.","الإعدادات"],
        "pt":["Guardar e sair","Não foi possível guardar. Tente novamente.","Definições"],
        "de":["Speichern und verlassen","Speichern fehlgeschlagen. Versuche es erneut.","Einstellungen"]}
    return ui.get(lang,ui.fr)[index]
