## Languages supported across Saaras, Language ID, Mayura and Bulbul.
class_name Languages
extends RefCounted

const ENGLISH: String = "en-IN"

## Code, short tag, and English name for every supported language.
const ALL: Array[Dictionary] = [
	{"code": "en-IN", "tag": "EN", "name": "English"},
	{"code": "hi-IN", "tag": "HI", "name": "Hindi"},
	{"code": "bn-IN", "tag": "BN", "name": "Bengali"},
	{"code": "ta-IN", "tag": "TA", "name": "Tamil"},
	{"code": "te-IN", "tag": "TE", "name": "Telugu"},
	{"code": "kn-IN", "tag": "KN", "name": "Kannada"},
	{"code": "ml-IN", "tag": "ML", "name": "Malayalam"},
	{"code": "mr-IN", "tag": "MR", "name": "Marathi"},
	{"code": "gu-IN", "tag": "GU", "name": "Gujarati"},
	{"code": "pa-IN", "tag": "PA", "name": "Punjabi"},
	{"code": "od-IN", "tag": "OD", "name": "Odia"},
]


static func normalize(raw: Variant) -> String:
	if not raw is String:
		return ""
	var code: String = str(raw).strip_edges()
	if code.is_empty() or code == "unknown":
		return ""
	if code == "or-IN":
		return "od-IN"
	if code == "en" or code.begins_with("en-"):
		return ENGLISH
	return code


static func is_supported(code: String) -> bool:
	for entry: Dictionary in ALL:
		if str(entry["code"]) == code:
			return true
	return false


static func name_of(code: String) -> String:
	for entry: Dictionary in ALL:
		if str(entry["code"]) == code:
			return str(entry["name"])
	return code
