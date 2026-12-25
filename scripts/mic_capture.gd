## Records the microphone in memory as 16 kHz mono while the player holds the talk button.
class_name MicCapture
extends Node

const SAMPLE_RATE: int = 16000
const MAX_SECONDS: float = 25.0
const MIN_SECONDS: float = 0.3
## Quieter than this for the whole clip counts as silence.
const SILENCE_PEAK: float = 0.012
const BUS: StringName = &"Microphone"
const MAC_PERMISSION: String = "macos.permission.RECORD_AUDIO"

var level: float = 0.0
var recording: bool = false

var _player: AudioStreamPlayer
var _effect: AudioEffectCapture
var _frames: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	# The bus is muted so the player never hears their own microphone.
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_mute(index, true)
	_effect = AudioEffectCapture.new()
	_effect.buffer_length = 0.5
	AudioServer.add_bus_effect(index, _effect)
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamMicrophone.new()
	_player.bus = BUS
	add_child(_player)


## Asks macOS for the microphone. True when it is already allowed.
func request_permission() -> bool:
	return OS.get_name() != "macOS" or OS.request_permission(MAC_PERMISSION)


func start() -> void:
	_frames = PackedVector2Array()
	_effect.clear_buffer()
	_player.play()
	recording = true


## Stops and returns the clip, or an empty array when nothing was said.
func stop() -> PackedFloat32Array:
	if not recording:
		return PackedFloat32Array()
	_drain()
	recording = false
	_player.stop()
	level = 0.0
	var clip: PackedFloat32Array = to_16khz_mono(_frames, AudioServer.get_mix_rate())
	_frames = PackedVector2Array()
	return clip if has_speech(clip) else PackedFloat32Array()


func is_full() -> bool:
	return _frames.size() >= int(MAX_SECONDS * AudioServer.get_mix_rate())


func _process(_delta: float) -> void:
	if recording:
		_drain()


func _drain() -> void:
	var chunk: PackedVector2Array = _effect.get_buffer(_effect.get_frames_available())
	if chunk.is_empty() or is_full():
		return
	_frames.append_array(chunk)
	var peak: float = 0.0
	for frame: Vector2 in chunk:
		peak = maxf(peak, absf(frame.x + frame.y) * 0.5)
	level = lerpf(level, peak, 0.5)


static func has_speech(clip: PackedFloat32Array) -> bool:
	if clip.size() < int(MIN_SECONDS * SAMPLE_RATE):
		return false
	for sample: float in clip:
		if absf(sample) > SILENCE_PEAK:
			return true
	return false


## Averages each group of source samples, which also filters what 16 kHz can't hold.
static func to_16khz_mono(frames: PackedVector2Array, source_rate: float) -> PackedFloat32Array:
	var step: float = source_rate / SAMPLE_RATE
	var out := PackedFloat32Array()
	out.resize(int(frames.size() / step))
	for i: int in out.size():
		var from: int = int(i * step)
		var to: int = maxi(from + 1, mini(int((i + 1) * step), frames.size()))
		var sum: float = 0.0
		for j: int in range(from, to):
			sum += (frames[j].x + frames[j].y) * 0.5
		out[i] = sum / (to - from)
	return out
