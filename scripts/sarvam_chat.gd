## Writes Apsara's grounded answer with Sarvam's conversational model.
class_name SarvamChat
extends RefCounted

const MODEL: String = "sarvam-105b-conversations"
const TIMEOUT_SEC: float = 30.0
const MAX_HISTORY: int = 6
const PERSONA: String = (
	"You are Apsara, a warm and quick-witted celestial guide. "
	+ "You are speaking aloud to a listener. Answer in English in one or two short sentences "
	+ "(under 35 words total), with no lists, emoji, markup or stage directions. "
	+ "Use ONLY the facts in the Notes below. Never invent places, people, rules or details "
	+ "that are not in the Notes. "
	+ "If the Notes do not cover the question, say gently in character that you do not know."
)

var _history: Array[Dictionary] = []


## On success `json` holds `text`, the line to show and speak.
func ask(
	api: SarvamApi, question: String, cards: Array[Dictionary] = []
) -> SarvamApi.Reply:
	var system_prompt: String = _build_system_prompt(cards)
	var messages: Array[Dictionary] = [{"role": "system", "content": system_prompt}]
	messages.append_array(_history)
	messages.append({"role": "user", "content": question})
	var reply: SarvamApi.Reply = await api.post_json(
		"/v2/chat/completions",
		{"model": MODEL, "messages": messages, "max_tokens": 80},
		TIMEOUT_SEC
	)
	if not reply.error.is_empty():
		return reply
	var text: String = _content(reply.json)
	if text.is_empty():
		reply.error = "I have no answer for that. Ask me another way."
		return reply
	reply.json["text"] = text
	_history.append({"role": "user", "content": question})
	_history.append({"role": "assistant", "content": text})
	while _history.size() > MAX_HISTORY:
		_history.pop_front()
	return reply


static func _build_system_prompt(cards: Array[Dictionary]) -> String:
	if cards.is_empty():
		return PERSONA + "\n\nNotes: None of your notes cover this question."
	var lines := PackedStringArray([PERSONA, "", "Notes:"])
	for card: Dictionary in cards:
		lines.append("- %s: %s" % [str(card.get("title", "")), str(card.get("text", ""))])
	return "\n".join(lines)


static func _content(json: Dictionary) -> String:
	var choices: Variant = json.get("choices")
	if not choices is Array or (choices as Array).is_empty() or not choices[0] is Dictionary:
		return ""
	var message: Variant = (choices[0] as Dictionary).get("message")
	if not message is Dictionary or not (message as Dictionary).get("content") is String:
		return ""
	return str(message["content"]).strip_edges()
