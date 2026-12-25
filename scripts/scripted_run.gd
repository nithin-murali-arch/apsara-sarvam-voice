## Asks recorded questions instead of using the microphone, then quits. For testing and recording:
##   "Apsara Voice" -- --ask=hello.wav,namaste.wav --voice=aparna_en_companion --save-to=replies
## WAV files must be 16-bit. Add --write-movie before the -- to save a video.
class_name ScriptedRun
extends Node

const PAUSE_SEC: float = 1.2
const AFTER_QUESTION_SEC: float = 0.3

var demo: Demo

var _files: PackedStringArray
var _voice: String = ""
var _save_to: String = ""
var _tts_model: String = ""


static func from_arguments(arguments: PackedStringArray) -> ScriptedRun:
	var run := ScriptedRun.new()
	for argument: String in arguments:
		var value: String = argument.get_slice("=", 1)
		match argument.get_slice("=", 0):
			"--ask":
				run._files = value.split(",", false)
			"--voice":
				run._voice = value
			"--save-to":
				run._save_to = value
			"--tts-model":
				run._tts_model = value
	if run._files.is_empty():
		run.free()
		return null
	return run


func _ready() -> void:
	var failed: bool = false
	if not _voice.is_empty() and not demo.set_voice(_voice):
		push_error("Unknown voice: " + _voice)
		get_tree().quit(1)
		return
	if not _tts_model.is_empty():
		demo.tts.model = _tts_model
	var question_player := AudioStreamPlayer.new()
	add_child(question_player)
	for path: String in _files:
		await get_tree().create_timer(PAUSE_SEC).timeout
		var clip: PackedFloat32Array = read_wav(path)
		if clip.is_empty():
			push_error("Not a 16-bit WAV with sound in it: " + path)
			failed = true
			continue
		demo.clear_history()
		var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if wav != null:
			demo.set_scripted_listening(true)
			question_player.stream = wav
			question_player.play()
			while question_player.playing:
				await get_tree().process_frame
			demo.set_scripted_listening(false)
			await get_tree().create_timer(AFTER_QUESTION_SEC).timeout
		demo.ask.call_deferred(clip)
		var result: Dictionary = await demo.turn_finished
		failed = failed or result.has("error")
		if result.has("wav") and not _save_to.is_empty():
			DirAccess.make_dir_recursive_absolute(_save_to)
			var out_name: String = "%s-%s.wav" % [path.get_file().get_basename(), result["voice"]]
			var out := FileAccess.open(_save_to.path_join(out_name), FileAccess.WRITE)
			out.store_buffer(result["wav"])
			out.close()
			result["saved"] = out_name
		result.erase("wav")
		print("turn ", JSON.stringify(result))
		while demo.is_speaking():
			await get_tree().process_frame
	await get_tree().create_timer(PAUSE_SEC).timeout
	get_tree().quit(1 if failed else 0)


func _process(delta: float) -> void:
	# Movie mode renders as fast as it can, but Sarvam answers in real time. Keep the two in step.
	if OS.has_feature("movie"):
		OS.delay_msec(int(delta * 1000.0))


static func read_wav(path: String) -> PackedFloat32Array:
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
	if wav == null or wav.format != AudioStreamWAV.FORMAT_16_BITS:
		return PackedFloat32Array()
	var channels: int = 2 if wav.stereo else 1
	var frames := PackedVector2Array()
	@warning_ignore("integer_division")
	frames.resize(wav.data.size() / (2 * channels))
	for i: int in frames.size():
		var left: float = wav.data.decode_s16(i * 2 * channels) / 32768.0
		var right: float = (
			wav.data.decode_s16((i * channels + 1) * 2) / 32768.0 if wav.stereo else left
		)
		frames[i] = Vector2(left, right)
	var clip: PackedFloat32Array = MicCapture.to_16khz_mono(frames, wav.mix_rate)
	return clip if MicCapture.has_speech(clip) else PackedFloat32Array()
