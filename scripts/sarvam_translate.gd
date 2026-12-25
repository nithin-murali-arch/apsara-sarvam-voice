## Mayura text translation between English and Indian languages.
class_name SarvamTranslate
extends RefCounted

const MODEL: String = "mayura:v1"
const FALLBACK_MODEL: String = "sarvam-translate:v1"
const MAX_CHARS: int = 1000
const TIMEOUT_SEC: float = 30.0


## On success `json` holds `text`, the translated string.
static func translate(
	api: SarvamApi,
	text: String,
	source_language: String,
	target_language: String,
	speaker_gender: String = ""
) -> SarvamApi.Reply:
	var use_mayura: bool = (
		Languages.is_supported(source_language) and Languages.is_supported(target_language)
	)
	var payload: Dictionary = {
		"input": _clip(text),
		"source_language_code": source_language,
		"target_language_code": target_language,
		"model": MODEL if use_mayura else FALLBACK_MODEL,
		"mode": "formal",
	}
	if use_mayura and not speaker_gender.is_empty():
		payload["speaker_gender"] = speaker_gender
	var reply: SarvamApi.Reply = await api.post_json("/translate", payload, TIMEOUT_SEC)
	if not reply.error.is_empty():
		return reply
	var translated: Variant = reply.json.get("translated_text")
	var out: String = str(translated).strip_edges() if translated is String else ""
	if out.is_empty():
		reply.error = "Sarvam returned an empty translation. Please try again."
		return reply
	reply.json["text"] = out
	return reply


static func _clip(text: String) -> String:
	return text if text.length() <= MAX_CHARS else text.left(MAX_CHARS)
