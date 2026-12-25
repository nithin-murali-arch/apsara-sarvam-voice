## Hold to talk: microphone, Saaras, Language ID, Mayura, EmbeddingGemma, Sarvam chat, then Bulbul.
class_name Demo
extends Control

signal turn_finished(result: Dictionary)

const TALK_KEY: Key = KEY_SPACE
const READY_TEXT: String = (
	"Hold Space or the button, and ask Apsara a question in English or 10 Indian languages"
)
const FLASH_NOTICE: String = "Bulbul v4 Pro isn't enabled for this key, so Apsara is using v4 Flash."

const TAG_LIT := Color(0.89, 0.72, 0.36)
const TAG_DIM := Color(0.36, 0.41, 0.54)

var tts := SarvamTts.new()
var knowledge := KnowledgeBase.new()

var _chat := SarvamChat.new()
## Goes up with every question, so an answer to an older one is dropped.
var _turn: int = 0
var _thinking: bool = false
var _scripted_listening: bool = false
var _tags: Dictionary[String, Label] = {}

@onready var api: SarvamApi = %Api
@onready var key_entry: KeyEntry = %KeyEntry
@onready var _mic: MicCapture = %Mic
@onready var _speaker: AudioStreamPlayer = %Speaker
@onready var _orb: Orb = %Orb
@onready var _status: Label = %Status
@onready var _tags_box: HBoxContainer = %Tags
@onready var _question: Label = %Question
@onready var _question_english: Label = %QuestionEnglish
@onready var _answer: Label = %Answer
@onready var _answer_sub: Label = %AnswerSub
@onready var _notice: Label = %Notice
@onready var _talk: Button = %Talk
@onready var _voice: OptionButton = %Voice


func _ready() -> void:
	_build_tags()
	for voice: Dictionary in SarvamTts.VOICES:
		_voice.add_item(str(voice["label"]))
	_talk.button_down.connect(start_listening)
	_talk.button_up.connect(stop_listening)
	_speaker.finished.connect(_show_ready)
	%ForgetKey.pressed.connect(_forget_key)
	key_entry.api = api
	key_entry.accepted.connect(_show_ready)
	_light_tag("")
	api.key = KeyStore.load_key()
	_show_ready()
	if api.key.is_empty():
		key_entry.open()
	var run: ScriptedRun = ScriptedRun.from_arguments(OS.get_cmdline_user_args())
	if run != null:
		run.demo = self
		add_child(run)


func _process(_delta: float) -> void:
	if _mic.recording:
		_orb.energy = _mic.level * 4.0
		if _mic.is_full():
			stop_listening()
	elif _scripted_listening:
		_orb.energy = 0.65
	elif _speaker.playing:
		_orb.energy = 0.75
	else:
		_orb.energy = 0.3 if _thinking else 0.05


func _unhandled_key_input(event: InputEvent) -> void:
	var press := event as InputEventKey
	if press.keycode != TALK_KEY or press.echo or key_entry.visible:
		return
	if press.pressed:
		start_listening()
	else:
		stop_listening()


func _notification(what: int) -> void:
	# The key-up never arrives once another window has focus.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		stop_listening()


func set_voice(id: String) -> bool:
	for i: int in SarvamTts.VOICES.size():
		if SarvamTts.VOICES[i]["id"] == id:
			_voice.select(i)
			return true
	return false


func clear_history() -> void:
	_chat = SarvamChat.new()


func set_scripted_listening(active: bool) -> void:
	_scripted_listening = active
	if active:
		_thinking = false
		_speaker.stop()
		_light_tag("")
		_question.text = ""
		_question_english.text = ""
		_answer.text = ""
		_answer_sub.text = ""
		_status.text = "Listening..."


func start_listening() -> void:
	if _mic.recording or key_entry.visible:
		return
	_turn += 1
	_thinking = false
	_speaker.stop()
	if not _mic.request_permission():
		_status.text = "Allow the microphone for Apsara Voice, then try again."
		return
	_mic.start()
	_status.text = "Listening..."


func stop_listening() -> void:
	if not _mic.recording:
		return
	var clip: PackedFloat32Array = _mic.stop()
	if clip.is_empty():
		_status.text = "I didn't hear anything. Hold the button while you speak."
		return
	ask(clip)


## One full round trip for a 16 kHz mono clip. Always ends with `turn_finished` unless replaced.
func ask(clip: PackedFloat32Array) -> void:
	_turn += 1
	var turn: int = _turn
	var result: Dictionary = {}
	_thinking = true
	_light_tag("")
	_question.text = ""
	_question_english.text = ""
	_answer.text = ""
	_answer_sub.text = ""
	_status.text = "Understanding you..."
	var heard: SarvamApi.Reply = await SarvamStt.transcribe(api, clip)
	if turn != _turn:
		return
	var words: String = str(heard.json.get("transcript", "")).strip_edges()
	if heard.error.is_empty() and words.is_empty():
		heard.error = "I couldn't make that out. Please try again."
	if not heard.error.is_empty():
		_fail(heard.error, result)
		return
	var stt_lang: String = Languages.normalize(heard.json.get("language_code"))
	var lid: SarvamApi.Reply = await SarvamLid.identify(api, words)
	if turn != _turn:
		return
	var lid_lang: String = str(lid.json.get("language_code", "")) if lid.error.is_empty() else ""
	var script_code: String = str(lid.json.get("script_code", "")) if lid.error.is_empty() else ""
	var lang: String = stt_lang if not stt_lang.is_empty() else lid_lang
	if lang.is_empty():
		lang = Languages.ENGLISH
	result["language"] = lang
	result["language_name"] = Languages.name_of(lang)
	result["lid_language"] = lid_lang
	result["script"] = script_code
	result["heard"] = words
	_question.text = words
	_light_tag(lang)

	var question_english: String = words
	if lang != Languages.ENGLISH:
		_status.text = "Translating..."
		var translated_q: SarvamApi.Reply = await SarvamTranslate.translate(
			api, words, lang, Languages.ENGLISH
		)
		if turn != _turn:
			return
		if not translated_q.error.is_empty():
			_fail(translated_q.error, result)
			return
		question_english = str(translated_q.json["text"])
		_question_english.text = question_english
	result["question"] = question_english

	_status.text = "Thinking..."
	var lookup: Dictionary = await knowledge.search(api, question_english)
	if turn != _turn:
		return
	var matched_cards: Array[Dictionary] = []
	for c: Variant in lookup.get("cards", []):
		if c is Dictionary:
			matched_cards.append(c as Dictionary)
	var card_ids := PackedStringArray()
	for c: Dictionary in matched_cards:
		card_ids.append(str(c.get("id", "")))
	result["cards"] = Array(card_ids)
	result["retrieval"] = str(lookup.get("method", ""))
	result["retrieval_score"] = float(lookup.get("top_score", 0.0))

	var answer: SarvamApi.Reply = await _chat.ask(api, question_english, matched_cards)
	if turn != _turn:
		return
	if not answer.error.is_empty():
		_fail(answer.error, result)
		return
	var answer_english: String = str(answer.json["text"])
	result["answer_english"] = answer_english

	var spoken_answer: String = answer_english
	var reply_lang: String = Languages.ENGLISH
	if lang != Languages.ENGLISH and Languages.is_supported(lang):
		_status.text = "Replying in %s..." % Languages.name_of(lang)
		var translated_a: SarvamApi.Reply = await SarvamTranslate.translate(
			api, answer_english, Languages.ENGLISH, lang, "Female"
		)
		if turn != _turn:
			return
		if not translated_a.error.is_empty():
			_fail(translated_a.error, result)
			return
		spoken_answer = str(translated_a.json["text"])
		reply_lang = lang
		_answer.text = spoken_answer
		_answer_sub.text = answer_english
	else:
		_answer.text = spoken_answer
		_answer_sub.text = ""
	result["answer"] = spoken_answer
	result["reply_language"] = reply_lang

	_status.text = "Finding my voice..."
	var voice: String = str(SarvamTts.VOICES[_voice.selected]["id"])
	var spoken: SarvamApi.Reply = await tts.speak(api, spoken_answer, voice, reply_lang)
	if turn != _turn:
		return
	if not spoken.error.is_empty():
		_fail(spoken.error, result)
		return
	result["voice"] = voice
	result["model"] = tts.model
	result["wav"] = spoken.json["wav"]
	var notices: PackedStringArray = []
	if tts.model == SarvamTts.FLASH:
		notices.append(FLASH_NOTICE)
	if lang != reply_lang:
		notices.append("Apsara heard %s and answered in English." % Languages.name_of(lang))
	_notice.text = " ".join(notices)
	_thinking = false
	_speaker.stream = AudioStreamWAV.load_from_buffer(result["wav"])
	_speaker.play()
	_status.text = (
		"Speaking %s (%s)..." % [Languages.name_of(reply_lang), script_code]
		if not script_code.is_empty() and reply_lang == lang
		else "Speaking %s..." % Languages.name_of(reply_lang)
	)
	turn_finished.emit(result)


func is_speaking() -> bool:
	return _speaker.playing


func _fail(message: String, result: Dictionary) -> void:
	_thinking = false
	_status.text = message
	result["error"] = message
	turn_finished.emit(result)


func _build_tags() -> void:
	for entry: Dictionary in Languages.ALL:
		var code: String = str(entry["code"])
		var label := Label.new()
		label.text = str(entry["tag"])
		label.tooltip_text = str(entry["name"])
		label.add_theme_font_size_override("font_size", 15)
		_tags_box.add_child(label)
		_tags[code] = label


## Lights the language she heard. Another language lights none, though its words still show.
func _light_tag(language: String) -> void:
	for code: String in _tags:
		_tags[code].modulate = TAG_LIT if code == language else TAG_DIM


func _show_ready() -> void:
	_status.text = READY_TEXT


func _forget_key() -> void:
	_turn += 1
	_thinking = false
	_speaker.stop()
	KeyStore.forget()
	api.key = ""
	_light_tag("")
	_question.text = ""
	_question_english.text = ""
	_answer.text = ""
	_answer_sub.text = ""
	_chat = SarvamChat.new()
	tts = SarvamTts.new()
	_notice.text = ""
	key_entry.open()
