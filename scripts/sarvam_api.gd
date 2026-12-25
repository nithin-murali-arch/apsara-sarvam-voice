## Sends requests to Sarvam. This is the only file that opens a connection or uses the key.
class_name SarvamApi
extends Node

const BASE_URL: String = "https://api.sarvam.ai"
const KEY_REFUSED: String = "Sarvam didn't accept this key."


## One answer from Sarvam. `error` is empty on success, otherwise a sentence to show.
class Reply:
	var status: int = 0
	var json: Dictionary = {}
	var error: String = ""


## Kept in memory only. `KeyStore` handles the saved copy.
var key: String = ""


func post_json(path: String, payload: Dictionary, timeout_sec: float) -> Reply:
	var body: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	return await post(path, "application/json", body, timeout_sec)


func post(path: String, content_type: String, body: PackedByteArray, timeout_sec: float) -> Reply:
	var http := HTTPRequest.new()
	http.timeout = timeout_sec
	# A redirect would carry the key to another address.
	http.max_redirects = 0
	http.download_chunk_size = 1 << 20
	add_child(http)
	var headers: PackedStringArray = [
		"api-subscription-key: " + key, "Content-Type: " + content_type
	]
	var reply := Reply.new()
	if http.request_raw(BASE_URL + path, headers, HTTPClient.METHOD_POST, body) != OK:
		reply.error = error_text(0)
	else:
		var result: Array = await http.request_completed
		reply.status = int(result[1]) if int(result[0]) == HTTPRequest.RESULT_SUCCESS else 0
		var parser := JSON.new()
		if (
			parser.parse((result[3] as PackedByteArray).get_string_from_utf8()) == OK
			and parser.data is Dictionary
		):
			reply.json = parser.data
		reply.error = error_text(reply.status)
	http.queue_free()
	print("sarvam %s status=%d request=%s" % [path, reply.status, request_id(reply.json)])
	return reply


static func error_text(status: int) -> String:
	match status:
		200:
			return ""
		0:
			return "I couldn't reach Sarvam. Check your connection and try again."
		401, 403:
			return KEY_REFUSED
		402:
			return "This Sarvam account is out of credits."
		429:
			return "Sarvam is busy. Wait a moment and try again."
	return "Sarvam couldn't answer that (error %d). Please try again." % status


static func request_id(json: Dictionary) -> String:
	return str(json.get("request_id", json.get("id", "-")))
