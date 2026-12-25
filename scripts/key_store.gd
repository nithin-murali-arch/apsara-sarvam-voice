## Saves the player's Sarvam key on this computer only.
##
## The file is scrambled with this computer's ID, so a copy is no use elsewhere. That is not strong
## protection from someone already using this account, so the demo also offers Forget key.
class_name KeyStore
extends RefCounted

const PATH: String = "user://sarvam_key.cfg"
const ENV: String = "SARVAM_API_KEY"


## The key from the environment if set, otherwise the saved one. Empty when there is none.
static func load_key() -> String:
	var from_env: String = OS.get_environment(ENV).strip_edges()
	if not from_env.is_empty():
		return from_env
	var file := ConfigFile.new()
	if file.load_encrypted_pass(PATH, _lock()) != OK:
		return ""
	return str(file.get_value("sarvam", "key", ""))


static func save_key(key: String) -> bool:
	var file := ConfigFile.new()
	file.set_value("sarvam", "key", key)
	if file.save_encrypted_pass(PATH, _lock()) != OK:
		return false
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(
			PATH, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
		)
	return true


static func forget() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


static func _lock() -> String:
	return "apsara-voice:" + OS.get_unique_id()
