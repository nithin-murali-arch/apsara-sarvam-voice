## Checks the key screen, the microphone and the talk loop against the real Sarvam service.
##   SARVAM_TEST_KEY=<your key> godot --headless --path . --script tests/check.gd
## It replaces any key saved by the app on this computer, and removes it at the end.
extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var key: String = OS.get_environment("SARVAM_TEST_KEY").strip_edges()
	if key.is_empty() or not OS.get_environment(KeyStore.ENV).is_empty():
		push_error("Set SARVAM_TEST_KEY, and leave %s unset." % KeyStore.ENV)
		quit(1)
		return
	KeyStore.forget()
	var demo: Demo = (load("res://scenes/demo.tscn") as PackedScene).instantiate()
	root.add_child(demo)
	var field: LineEdit = demo.key_entry.get_node("%Key")
	var message: Label = demo.key_entry.get_node("%Message")
	_check(demo.key_entry.visible, "first run asks for a key")
	_check(field.secret, "the key is hidden while typing")

	field.text = "not-a-real-key"
	await demo.key_entry.submit()
	_check(message.text == SarvamApi.KEY_REFUSED, "a wrong key is refused: " + message.text)
	_check(demo.key_entry.visible and KeyStore.load_key().is_empty(), "a wrong key is not saved")

	field.text = "  %s\n" % key
	await demo.key_entry.submit()
	_check(not demo.key_entry.visible, "a working key opens the main screen")
	_check(KeyStore.load_key() == key, "the key is still there next time")
	var saved: PackedByteArray = FileAccess.get_file_as_bytes(KeyStore.PATH)
	_check(
		not saved.hex_encode().contains(key.to_utf8_buffer().hex_encode()),
		"no readable key on disk"
	)
	if OS.get_name() != "Windows":
		_check(
			FileAccess.get_unix_permissions(KeyStore.PATH) == 0x180, "only this user can read it"
		)

	var status: Label = demo.get_node("%Status")
	demo.start_listening()
	if status.text == "Listening...":
		await create_timer(0.5).timeout
		demo.stop_listening()
		_check(status.text.begins_with("I didn't hear"), "silence is not sent: " + status.text)
	else:
		print("SKIP microphone: ", status.text)

	demo.tts.model = "bulbul:not-enabled"
	var spoken: SarvamApi.Reply = await demo.tts.speak(
		demo.api, "I am still here.", str(SarvamTts.VOICES[0]["id"])
	)
	_check(spoken.error.is_empty(), "a refused voice model falls back")
	_check(demo.tts.model == SarvamTts.FLASH, "and stays on v4 Flash")
	_check(SarvamTts.clip("Yes. " + "a".repeat(600)) == "Yes.", "long text ends on a sentence")

	(demo.get_node("%ForgetKey") as Button).pressed.emit()
	_check(
		demo.key_entry.visible and demo.api.key.is_empty(), "Forget key returns to the key screen"
	)
	_check(not FileAccess.file_exists(KeyStore.PATH), "Forget key deletes the saved key")
	print("checks failed: ", _failures)
	quit(mini(_failures, 1))


func _check(passed: bool, what: String) -> void:
	print("PASS " if passed else "FAIL ", what)
	if not passed:
		_failures += 1
