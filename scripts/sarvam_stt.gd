## Saaras speech to text. Transcribes spoken audio and detects its language.
class_name SarvamStt
extends RefCounted

const MODEL: String = "saaras:v4"
const TIMEOUT_SEC: float = 30.0


## On success `json` holds `transcript` (spoken script) and `language_code` (detected BCP-47 code).
static func transcribe(api: SarvamApi, pcm_16khz_mono: PackedFloat32Array) -> SarvamApi.Reply:
	var boundary: String = "apsara-" + Crypto.new().generate_random_bytes(12).hex_encode()
	var body := PackedByteArray()
	for field: Array in [
		["model", MODEL], ["mode", "transcribe"], ["language_code", "unknown"]
	]:
		body.append_array(
			(
				(
					'--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n'
					% [boundary, field[0], field[1]]
				)
				. to_utf8_buffer()
			)
		)
	(
		body
		. append_array(
			(
				(
					(
						'--%s\r\nContent-Disposition: form-data; name="file"; filename="question.wav"\r\n'
						+ "Content-Type: audio/wav\r\n\r\n"
					)
					% boundary
				)
				. to_utf8_buffer()
			)
		)
	)
	body.append_array(to_wav(pcm_16khz_mono, MicCapture.SAMPLE_RATE))
	body.append_array(("\r\n--%s--\r\n" % boundary).to_utf8_buffer())
	return await api.post(
		"/speech-to-text", "multipart/form-data; boundary=" + boundary, body, TIMEOUT_SEC
	)


## 16-bit mono WAV bytes.
static func to_wav(samples: PackedFloat32Array, rate: int) -> PackedByteArray:
	var size: int = samples.size() * 2
	var out: PackedByteArray = "RIFF".to_ascii_buffer()
	out.resize(44 + size)
	out.encode_u32(4, 36 + size)
	for tag: Array in [[8, "WAVEfmt "], [36, "data"]]:
		var bytes: PackedByteArray = str(tag[1]).to_ascii_buffer()
		for i: int in bytes.size():
			out[int(tag[0]) + i] = bytes[i]
	out.encode_u32(16, 16)
	out.encode_u16(20, 1)
	out.encode_u16(22, 1)
	out.encode_u32(24, rate)
	out.encode_u32(28, rate * 2)
	out.encode_u16(32, 2)
	out.encode_u16(34, 16)
	out.encode_u32(40, size)
	for i: int in samples.size():
		out.encode_s16(44 + i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	return out
