## Bulbul text to speech. Speaks with v4 Pro, or with v4 Flash when the key can't use Pro.
class_name SarvamTts
extends RefCounted

const PRO: String = "bulbul:v4-pro"
const FLASH: String = "bulbul:v4-flash"
const MAX_CHARS: int = 500
const TIMEOUT_SEC: float = 90.0
## Pro is in limited access. These answers mean the request was refused, not that Sarvam is down.
const REFUSED: Array[int] = [400, 401, 403, 404, 422]
const VOICES: Array[Dictionary] = [
	{"id": "aparna_en_companion", "label": "Aparna, companion"},
	{"id": "ishita_enhi_companion", "label": "Ishita, companion"},
	{"id": "ishita_hi_devotional", "label": "Ishita, devotional"},
]

## The model in use. Moves from Pro to Flash once, after Flash has accepted a line Pro refused.
var model: String = PRO


## On success `json` holds `wav`, the bytes of a WAV file.
func speak(
	api: SarvamApi,
	text: String,
	voice: String,
	language_code: String = Languages.ENGLISH
) -> SarvamApi.Reply:
	var reply: SarvamApi.Reply = await _request(api, text, voice, language_code, model)
	if model != FLASH and REFUSED.has(reply.status):
		reply = await _request(api, text, voice, language_code, FLASH)
		if reply.error.is_empty():
			model = FLASH
	return reply


func _request(
	api: SarvamApi,
	text: String,
	voice: String,
	language_code: String,
	with_model: String
) -> SarvamApi.Reply:
	var reply: SarvamApi.Reply = await (
		api
		. post_json(
			"/text-to-speech",
			{
				"text": clip(text),
				"language_code": language_code,
				"model": with_model,
				"speaker": voice,
			},
			TIMEOUT_SEC
		)
	)
	if not reply.error.is_empty():
		return reply
	var audios: Variant = reply.json.get("audios")
	if audios is Array and not (audios as Array).is_empty() and audios[0] is String:
		reply.json["wav"] = Marshalls.base64_to_raw(str(audios[0]))
	if (reply.json.get("wav", PackedByteArray()) as PackedByteArray).size() <= 44:
		reply.error = "Sarvam sent no audio for that. Please try again."
	return reply


## Pro takes 500 characters a request. Longer text is cut after its last whole sentence that fits.
static func clip(text: String) -> String:
	if text.length() <= MAX_CHARS:
		return text
	var head: String = text.left(MAX_CHARS)
	var end: int = maxi(
		maxi(head.rfind("."), head.rfind("।")), maxi(head.rfind("!"), head.rfind("?"))
	)
	return head.left(end + 1) if end > 0 else head
