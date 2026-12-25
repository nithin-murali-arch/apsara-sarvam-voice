## Loads local reference notes and retrieves the best matches for a question.
## Uses Sarvam EmbeddingGemma 2 when available, with keyword scoring as a fallback.
class_name KnowledgeBase
extends RefCounted

const SAMPLE_CARDS_PATH: String = "res://data/cards/sample.json"
const LOCAL_CARDS_PATH: String = "res://data/cards/local.json"
const USER_CARDS_PATH: String = "user://cards.json"
const CARDS_ENV: String = "APSARA_CARDS_PATH"
const TOP_K: int = 4
const MIN_EMBED_SCORE: float = 0.70

const STOPWORDS: PackedStringArray = [
	"a", "an", "and", "are", "as", "at", "be", "by", "can", "do", "does", "for", "from",
	"get", "how", "i", "in", "is", "it", "me", "my", "of", "on", "or", "tell", "the",
	"this", "to", "what", "when", "where", "which", "who", "will", "with", "you", "your",
]

var cards: Array[Dictionary] = []
var loaded_path: String = ""
var _vectors: Array[PackedFloat32Array] = []


static func resolve_cards_path() -> String:
	var from_env: String = OS.get_environment(CARDS_ENV).strip_edges()
	if not from_env.is_empty() and FileAccess.file_exists(from_env):
		return from_env
	if FileAccess.file_exists(USER_CARDS_PATH):
		return USER_CARDS_PATH
	var beside_exe: String = OS.get_executable_path().get_base_dir().path_join("cards.json")
	if not beside_exe.is_empty() and FileAccess.file_exists(beside_exe):
		return beside_exe
	if FileAccess.file_exists(LOCAL_CARDS_PATH):
		return LOCAL_CARDS_PATH
	return SAMPLE_CARDS_PATH


func load_cards(path: String = "") -> bool:
	cards.clear()
	_vectors.clear()
	loaded_path = ""
	var target: String = path if not path.is_empty() else resolve_cards_path()
	var text: String = FileAccess.get_file_as_string(target)
	if text.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Array:
		return false
	for item: Variant in parsed as Array:
		if item is Dictionary:
			cards.append(item as Dictionary)
	if not cards.is_empty():
		loaded_path = target
	return not cards.is_empty()


## Returns up to TOP_K matching cards, or an empty array when the question is outside the cards.
func search(api: SarvamApi, query: String, limit: int = TOP_K) -> Dictionary:
	if cards.is_empty():
		load_cards()
	var cleaned: String = query.strip_edges()
	if cleaned.is_empty() or cards.is_empty():
		return {"cards": [], "method": "none", "top_score": 0.0}

	var semantic: Dictionary = await _search_embeddings(api, cleaned, limit)
	if not semantic.is_empty():
		return semantic
	return _search_keywords(cleaned, limit)


func _search_embeddings(api: SarvamApi, query: String, limit: int) -> Dictionary:
	if api == null or api.key.is_empty():
		return {}
	if _vectors.size() != cards.size():
		var docs := PackedStringArray()
		for card: Dictionary in cards:
			docs.append(
				"title: %s | text: %s" % [str(card.get("title", "")), str(card.get("text", ""))]
			)
		var doc_reply: SarvamApi.Reply = await SarvamEmbeddings.embed(api, docs)
		if not doc_reply.error.is_empty():
			return {}
		_vectors = doc_reply.json["vectors"]

	var q_reply: SarvamApi.Reply = await SarvamEmbeddings.embed(
		api, PackedStringArray(["task: search result | query: " + query])
	)
	if not q_reply.error.is_empty():
		return {}
	var q_vec: PackedFloat32Array = (q_reply.json["vectors"] as Array)[0]

	var tokens: PackedStringArray = _tokenize(query)
	var scored: Array[Dictionary] = []
	for i: int in cards.size():
		var score: float = SarvamEmbeddings.dot(q_vec, _vectors[i]) + _exact_keyword_bonus(cards[i], tokens)
		scored.append({"index": i, "score": score})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])

	var top_score: float = float(scored[0]["score"]) if not scored.is_empty() else 0.0
	var matched: Array[Dictionary] = []
	for item: Dictionary in scored:
		if matched.size() >= limit or float(item["score"]) < MIN_EMBED_SCORE:
			break
		matched.append(cards[int(item["index"])])
	return {"cards": matched, "method": "embeddings", "top_score": top_score}


func _search_keywords(query: String, limit: int) -> Dictionary:
	var tokens: PackedStringArray = _tokenize(query)
	if tokens.is_empty():
		return {"cards": [], "method": "keywords", "top_score": 0.0}
	var scored: Array[Dictionary] = []
	for i: int in cards.size():
		var score: float = _keyword_score(cards[i], tokens)
		if score > 0.0:
			scored.append({"index": i, "score": score})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	var top_score: float = float(scored[0]["score"]) if not scored.is_empty() else 0.0
	var matched: Array[Dictionary] = []
	for item: Dictionary in scored:
		if matched.size() >= limit:
			break
		matched.append(cards[int(item["index"])])
	return {"cards": matched, "method": "keywords", "top_score": top_score}


static func _exact_keyword_bonus(card: Dictionary, tokens: PackedStringArray) -> float:
	var kw_list: Array = card.get("keywords", []) if card.get("keywords") is Array else []
	var bonus: float = 0.0
	for token: String in tokens:
		for kw: Variant in kw_list:
			if str(kw).to_lower() == token:
				bonus += 0.03
				break
	return minf(bonus, 0.09)


static func _keyword_score(card: Dictionary, tokens: PackedStringArray) -> float:
	var title: String = str(card.get("title", "")).to_lower()
	var text: String = str(card.get("text", "")).to_lower()
	var kw_list: Array = card.get("keywords", []) if card.get("keywords") is Array else []
	var score: float = 0.0
	for token: String in tokens:
		for kw: Variant in kw_list:
			var k: String = str(kw).to_lower()
			if k == token:
				score += 4.0
			elif k.contains(token) or token.contains(k):
				score += 2.0
		if title.contains(token):
			score += 2.5
		if text.contains(token):
			score += 1.0
	return score


static func _tokenize(text: String) -> PackedStringArray:
	var lowered: String = text.to_lower()
	var out := PackedStringArray()
	var current: String = ""
	for i: int in lowered.length():
		var ch: String = lowered[i]
		var is_alnum: bool = (
			(ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-"
		)
		if is_alnum:
			current += ch
		else:
			if current.length() >= 2 and not STOPWORDS.has(current) and not out.has(current):
				out.append(current)
			current = ""
	if current.length() >= 2 and not STOPWORDS.has(current) and not out.has(current):
		out.append(current)
	return out
