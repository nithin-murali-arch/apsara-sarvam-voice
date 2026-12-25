# Apsara Voice

Ask Apsara a question aloud in English, Hindi or Tamil. She shows what she heard in English and
answers in her own voice.

Built with [Sarvam AI](https://www.sarvam.ai) and [Godot](https://godotengine.org) for the Sarvam
Year-End Hackathon.

## Download

| Computer | File |
|---|---|
| Mac (Apple silicon or Intel) | [ApsaraVoice-mac.zip](https://github.com/nithin-murali-arch/apsara-sarvam-voice/releases/latest/download/ApsaraVoice-mac.zip) |
| Windows (64-bit) | [ApsaraVoice-windows.zip](https://github.com/nithin-murali-arch/apsara-sarvam-voice/releases/latest/download/ApsaraVoice-windows.zip) |

The Windows build has been exported but not yet tried on a Windows computer.

## Set up

1. Download and unzip the file for your computer.
2. Open the app. It isn't signed with a paid developer certificate, so the first time:
   - **Mac:** try to open it, then go to System Settings > Privacy & Security and choose **Open Anyway**.
   - **Windows:** choose **More info**, then **Run anyway**.
3. Paste your Sarvam API key. You can create one on
   [Sarvam's dashboard](https://indus.sarvam.ai/key-management).
4. Hold **Space** or the **Hold to talk** button, ask your question, then let go. Allow the
   microphone when your computer asks.

You can switch between three voices at any time.

## How it works

```text
microphone -> Saaras v4 (speech to English text) -> Sarvam-105B conversations (her answer) -> Bulbul v4 Pro (her voice)
```

| Step | Sarvam model | Script |
|---|---|---|
| Hears English, Hindi or Tamil, and returns English | `saaras:v4`, `translate` mode | `scripts/sarvam_stt.gd` |
| Writes a short answer in character | `sarvam-105b-conversations` | `scripts/sarvam_chat.gd` |
| Speaks the answer | `bulbul:v4-pro` | `scripts/sarvam_tts.gd` |

Bulbul v4 Pro is in limited access. If your key can't use it, Apsara switches to `bulbul:v4-flash`
and tells you on screen.

## Your key and your voice

- The key is saved on your computer, readable only by your user account and scrambled with the
  computer's ID. **Forget key** deletes it. It is never written to a log.
- Your recordings and questions go only to `api.sarvam.ai`, and recordings are never saved to disk.
  There is no other server.

## Run from source

Open the folder in Godot 4.7 and press Play. You can set `SARVAM_API_KEY` to skip the key screen.

To check the key screen, the voice fallback and the saved key against the real service:

```sh
godot --headless --path . --import
SARVAM_TEST_KEY=<your key> godot --headless --path . --script tests/check.gd
```

To ask recorded questions instead of using a microphone, give the app 16-bit WAV files:

```sh
"Apsara Voice.app/Contents/MacOS/Apsara Voice" -- --ask=/path/to/question.wav
```

## Licence

[MIT](LICENSE). The downloads include the Godot Engine, which is also under the MIT licence.
See [godotengine.org/license](https://godotengine.org/license).
