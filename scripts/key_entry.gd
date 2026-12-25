## First screen: the player pastes their own Sarvam key. It is checked with Sarvam, then saved.
class_name KeyEntry
extends Control

signal accepted

const KEY_PAGE: String = "https://indus.sarvam.ai/key-management"

var api: SarvamApi

@onready var _field: LineEdit = %Key
@onready var _continue: Button = %Continue
@onready var _message: Label = %Message


func _ready() -> void:
	_continue.pressed.connect(submit)
	_field.text_submitted.connect(func(_text: String) -> void: submit())
	%GetKey.pressed.connect(func() -> void: OS.shell_open(KEY_PAGE))


func open() -> void:
	_field.clear()
	_message.text = ""
	show()
	_field.grab_focus()


func submit() -> void:
	var key: String = _field.text.strip_edges()
	if key.is_empty() or _continue.disabled:
		return
	_continue.disabled = true
	_message.text = "Checking your key with Sarvam..."
	api.key = key
	var reply: SarvamApi.Reply = await (
		api
		. post_json(
			"/v2/chat/completions",
			{
				"model": SarvamChat.MODEL,
				"messages": [{"role": "user", "content": "Hello"}],
				"max_tokens": 1,
			},
			SarvamChat.TIMEOUT_SEC
		)
	)
	_continue.disabled = false
	if not reply.error.is_empty():
		api.key = ""
		_message.text = reply.error
		return
	_field.clear()
	if not KeyStore.save_key(key):
		push_warning("The key could not be saved, so it will be asked for again next time.")
	hide()
	accepted.emit()
