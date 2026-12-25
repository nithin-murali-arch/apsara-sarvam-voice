## Sarvam text embeddings (EmbeddingGemma 2) for matching questions to reference notes.
class_name SarvamEmbeddings
extends RefCounted

const MODEL: String = "embeddinggemma-2"
const TIMEOUT_SEC: float = 30.0


## On success `json` holds `vectors`, an Array of PackedFloat32Array matching `inputs` in order.
static func embed(api: SarvamApi, inputs: PackedStringArray) -> SarvamApi.Reply:
	var reply: SarvamApi.Reply = await (
		api.post_json("/v2/embeddings", {"model": MODEL, "input": Array(inputs)}, TIMEOUT_SEC)
	)
	if not reply.error.is_empty():
		return reply
	var data: Variant = reply.json.get("data")
	if not data is Array or (data as Array).size() != inputs.size():
		reply.error = "Sarvam returned unexpected embedding data."
		return reply
	var vectors: Array[PackedFloat32Array] = []
	vectors.resize(inputs.size())
	for item: Variant in data as Array:
		if not item is Dictionary:
			reply.error = "Sarvam returned a malformed embedding entry."
			return reply
		var entry := item as Dictionary
		var idx: int = int(entry.get("index", -1))
		var raw: Variant = entry.get("embedding")
		if idx < 0 or idx >= inputs.size() or not raw is Array or (raw as Array).is_empty():
			reply.error = "Sarvam returned an empty embedding vector."
			return reply
		var vec := PackedFloat32Array()
		vec.resize((raw as Array).size())
		for i: int in vec.size():
			vec[i] = float(raw[i])
		vectors[idx] = vec
	reply.json["vectors"] = vectors
	return reply


## Cosine similarity for unit-length vectors returned by EmbeddingGemma 2.
static func dot(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var n: int = mini(a.size(), b.size())
	var sum: float = 0.0
	for i: int in n:
		sum += a[i] * b[i]
	return sum
