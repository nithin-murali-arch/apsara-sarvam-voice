## Sarvam text language and script identification.
class_name SarvamLid
extends RefCounted

const MAX_CHARS: int = 1000
const TIMEOUT_SEC: float = 30.0


## On success `json` holds `language_code` and `script_code`.
static func identify(api: SarvamApi, text: String) -> SarvamApi.Reply:
	var clipped: String = text if text.length() <= MAX_CHARS else text.left(MAX_CHARS)
	var reply: SarvamApi.Reply = await (
		api.post_json("/text-lid", {"input": clipped}, TIMEOUT_SEC)
	)
	if not reply.error.is_empty():
		return reply
	var code: String = Languages.normalize(reply.json.get("language_code"))
	var raw_script: Variant = reply.json.get("script_code")
	var script_code: String = str(raw_script).strip_edges() if raw_script is String else ""
	reply.json["language_code"] = code
	reply.json["script_code"] = script_code
	return reply
