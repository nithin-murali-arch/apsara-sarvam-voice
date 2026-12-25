## Proves every supported language end to end through the app's own STT -> Language ID ->
## Mayura -> EmbeddingGemma -> chat -> Mayura -> Bulbul loop, saving transcripts and audio
## under tests/round_trip.
##   SARVAM_API_KEY=<your key> godot --headless --path . --script tests/round_trip.gd
extends SceneTree

const QUESTIONS_BY_LANG: Dictionary[String, String] = {
	"en-IN": "Where do new visitors start in Nirmalpur?",
	"hi-IN": "How do I cross the river by ferry?",
	"bn-IN": "What does Mira serve at the Riverside Tea House?",
	"ta-IN": "Where can I find red clay for pottery in Nirmalpur?",
	"te-IN": "When does the Evening Lantern Festival take place?",
	"kn-IN": "Where do new visitors get a village map?",
	"ml-IN": "How often does the rope ferry cross the river?",
	"mr-IN": "Where is the Riverside Tea House located?",
	"gu-IN": "What does the village potter make with red clay?",
	"pa-IN": "When do musicians play under the banyan tree?",
	"od-IN": "Does the river ferry crossing cost any money?",
}
const UNCOVERED_QUESTION: String = "How do I tame a flying dragon mount?"
const OUT_DIR: String = "res://tests/round_trip"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var key: String = OS.get_environment(KeyStore.ENV).strip_edges()
	if key.is_empty():
		push_error("Set %s to run round-trip language checks." % KeyStore.ENV)
		quit(1)
		return
	var out_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var demo: Demo = (load("res://scenes/demo.tscn") as PackedScene).instantiate()
	root.add_child(demo)
	await process_frame

	var only_code: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only_code = arg.get_slice("=", 1).strip_edges()

	var voice: String = str(SarvamTts.VOICES[0]["id"])
	var summary: Array[Dictionary] = []

	for entry: Dictionary in Languages.ALL:
		var code: String = str(entry["code"])
		var lang_name: String = str(entry["name"])
		if not only_code.is_empty() and code != only_code:
			var existing: Variant = JSON.parse_string(
				FileAccess.get_file_as_string(out_abs.path_join("%s.json" % code))
			)
			if existing is Dictionary:
				summary.append(existing as Dictionary)
				if not bool((existing as Dictionary).get("passed", false)):
					_failures += 1
			continue
		var question_en: String = str(
			QUESTIONS_BY_LANG.get(code, "Where do new visitors start in Nirmalpur?")
		)
		demo.clear_history()

		var prompt_text: String = question_en
		if code != Languages.ENGLISH:
			var q_tr: SarvamApi.Reply = await SarvamTranslate.translate(
				demo.api, question_en, Languages.ENGLISH, code
			)
			if not q_tr.error.is_empty():
				_record_failure(summary, code, lang_name, "seed translate failed: " + q_tr.error)
				continue
			prompt_text = str(q_tr.json["text"])

		var seed_tts: SarvamApi.Reply = await demo.tts.speak(demo.api, prompt_text, voice, code)
		if not seed_tts.error.is_empty():
			_record_failure(summary, code, lang_name, "seed tts failed: " + seed_tts.error)
			continue
		var q_wav_name: String = "%s-question.wav" % code
		var q_wav_path: String = out_abs.path_join(q_wav_name)
		_write_bytes(q_wav_path, seed_tts.json["wav"])

		var clip: PackedFloat32Array = ScriptedRun.read_wav(q_wav_path)
		if clip.is_empty():
			_record_failure(summary, code, lang_name, "seed wav failed ScriptedRun.read_wav")
			continue

		demo.ask.call_deferred(clip)
		var result: Dictionary = await demo.turn_finished
		var wav: PackedByteArray = result.get("wav", PackedByteArray())
		result.erase("wav")

		var reply_wav_name: String = "%s-reply.wav" % code
		var reply_wav_path: String = out_abs.path_join(reply_wav_name)
		if wav.size() > 44:
			_write_bytes(reply_wav_path, wav)

		var errors: PackedStringArray = []
		if result.has("error"):
			errors.append(str(result["error"]))
		if str(result.get("language", "")) != code:
			errors.append(
				"detected %s, expected %s" % [str(result.get("language", "")), code]
			)
		if str(result.get("script", "")).is_empty():
			errors.append("empty script_code from text-lid")
		if str(result.get("heard", "")).is_empty():
			errors.append("empty heard transcript")
		if str(result.get("question", "")).is_empty():
			errors.append("empty English question")
		if (result.get("cards", []) as Array).is_empty():
			errors.append("no reference notes matched")
		if str(result.get("answer_english", "")).is_empty():
			errors.append("empty English answer")
		if str(result.get("answer", "")).is_empty():
			errors.append("empty spoken answer")
		if str(result.get("reply_language", "")) != code:
			errors.append(
				"replied in %s, expected %s" % [str(result.get("reply_language", "")), code]
			)
		if wav.size() <= 44:
			errors.append("no reply WAV saved")

		var record: Dictionary = {
			"language": code,
			"language_name": lang_name,
			"passed": errors.is_empty(),
			"errors": Array(errors),
			"seed_question_en": question_en,
			"seed_question_spoken": prompt_text,
			"question_wav": "tests/round_trip/" + q_wav_name,
			"reply_wav": "tests/round_trip/" + reply_wav_name if wav.size() > 44 else "",
			"reply_wav_bytes": wav.size(),
			"detected_language": str(result.get("language", "")),
			"lid_language": str(result.get("lid_language", "")),
			"script": str(result.get("script", "")),
			"heard": str(result.get("heard", "")),
			"question_english": str(result.get("question", "")),
			"retrieval": str(result.get("retrieval", "")),
			"retrieval_score": float(result.get("retrieval_score", 0.0)),
			"cards": result.get("cards", []),
			"answer_english": str(result.get("answer_english", "")),
			"answer": str(result.get("answer", "")),
			"reply_language": str(result.get("reply_language", "")),
			"voice": str(result.get("voice", "")),
			"tts_model": str(result.get("model", "")),
		}
		_write_text(out_abs.path_join("%s.json" % code), JSON.stringify(record, "\t") + "\n")
		summary.append(record)
		if errors.is_empty():
			print(
				"PASS ",
				code,
				" (",
				lang_name,
				", ",
				record["script"],
				") cards=",
				record["cards"],
				" wav=",
				wav.size(),
				"B"
			)
		else:
			_failures += 1
			print("FAIL ", code, " (", lang_name, "): ", "; ".join(errors))

	# Also generate a seeded clip for an uncovered question so scripted demos can prove refusal.
	var unc_tts: SarvamApi.Reply = await demo.tts.speak(
		demo.api, UNCOVERED_QUESTION, voice, Languages.ENGLISH
	)
	if unc_tts.error.is_empty():
		_write_bytes(out_abs.path_join("en-IN-uncovered-question.wav"), unc_tts.json["wav"])

	_write_text(out_abs.path_join("summary.json"), JSON.stringify(summary, "\t") + "\n")
	demo.queue_free()
	await process_frame
	print("round-trip languages failed: ", _failures, " / ", Languages.ALL.size())
	quit(mini(_failures, 1))


func _record_failure(
	summary: Array[Dictionary], code: String, lang_name: String, reason: String
) -> void:
	_failures += 1
	print("FAIL ", code, " (", lang_name, "): ", reason)
	var record: Dictionary = {
		"language": code,
		"language_name": lang_name,
		"passed": false,
		"errors": [reason],
	}
	summary.append(record)


static func _write_bytes(path: String, data: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


static func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
