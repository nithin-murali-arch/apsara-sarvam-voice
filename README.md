# Apsara Voice

Ask Apsara a question aloud in English or any of 10 Indian languages. She shows what she heard in
its original script alongside an English line, looks up matching local notes, answers in character,
and replies aloud in the language you spoke.

Built with [Sarvam AI](https://www.sarvam.ai) and [Godot](https://godotengine.org) for the Sarvam
Year-End Hackathon.

## Progress

- **25 Dec (v0.2.1):** Expanded from 3 languages with English replies in v0.1.0 to 11 languages
  where Apsara replies aloud in the speaker's own language (English, Hindi, Bengali, Tamil, Telugu,
  Kannada, Malayalam, Marathi, Gujarati, Punjabi, and Odia). Wired up the full Sarvam pipeline —
  `saaras:v4`, Language Identification (`/text-lid`), `mayura:v1`, `embeddinggemma-2`,
  `sarvam-105b-conversations`, and `bulbul:v4-pro` (with automatic `bulbul:v4-flash` fallback) —
  with language tags, dual-script display, and end-to-end round-trip checks across all 11
  languages.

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
microphone
  -> Saaras v4 (transcribe + detect language)
  -> Language ID (confirm language + script)
  -> Mayura v1 (translate question to English)
  -> EmbeddingGemma 2 (retrieve matching notes)
  -> Sarvam-105B conversations (grounded answer from those notes)
  -> Mayura v1 (translate reply to the speaker's language)
  -> Bulbul v4 Pro (speak the reply in that language)
```

For English questions, the two Mayura translation steps are skipped.

### Sarvam products used

| Step | Sarvam product & endpoint | Script | What it does |
|---|---|---|---|
| Speech recognition | `saaras:v4` (`POST /speech-to-text`, `mode: "transcribe"`) | `scripts/sarvam_stt.gd` | Transcribes your question in its original script and detects the spoken language |
| Language & script ID | Language Identification (`POST /text-lid`) | `scripts/sarvam_lid.gd` | Identifies the transcript's language and script (`Deva`, `Taml`, `Telu`, etc.) and backs up speech language detection |
| Translation | `mayura:v1` (`POST /translate`, `mode: "formal"`) | `scripts/sarvam_translate.gd` | Translates non-English questions into English for display and retrieval, and translates Apsara's answer back into the speaker's language (`speaker_gender: "Female"`); falls back to `sarvam-translate:v1` for languages outside Mayura's 11 |
| Semantic retrieval | `embeddinggemma-2` (`POST /v2/embeddings`) | `scripts/sarvam_embeddings.gd` | Embeds local reference notes and each question to find the closest matches |
| Grounded reply | `sarvam-105b-conversations` (`POST /v2/chat/completions`) | `scripts/sarvam_chat.gd` | Writes a short spoken answer in character using only the matched notes, or says she doesn't know when none match |
| Speech synthesis | `bulbul:v4-pro` (`POST /text-to-speech`, fallback `bulbul:v4-flash`) | `scripts/sarvam_tts.gd` | Speaks Apsara's reply in the detected language |

Bulbul v4 Pro is in limited access. If your key can't use it, Apsara switches to `bulbul:v4-flash`
and tells you on screen.

## Tested languages

Every language below passed a headless end-to-end round trip (`tests/round_trip.gd`): a question
about the bundled sample village (`data/cards/sample.json`) was translated and synthesized with
Bulbul, then fed through the app's own `Demo.ask()` pipeline (Saaras -> Language ID -> Mayura ->
EmbeddingGemma -> Sarvam-105B -> Mayura -> Bulbul).

| Language | Code | Script | Question tested | Transcript & metadata | Output audio |
|---|---|---|---|---|---|
| English | `en-IN` | `Latn` | Where do new visitors start in Nirmalpur? | [en-IN.json](tests/round_trip/en-IN.json) | [en-IN-reply.wav](tests/round_trip/en-IN-reply.wav) |
| Hindi | `hi-IN` | `Deva` | How do I cross the river by ferry? | [hi-IN.json](tests/round_trip/hi-IN.json) | [hi-IN-reply.wav](tests/round_trip/hi-IN-reply.wav) |
| Bengali | `bn-IN` | `Beng` | What does Mira serve at the Riverside Tea House? | [bn-IN.json](tests/round_trip/bn-IN.json) | [bn-IN-reply.wav](tests/round_trip/bn-IN-reply.wav) |
| Tamil | `ta-IN` | `Taml` | Where can I find red clay for pottery in Nirmalpur? | [ta-IN.json](tests/round_trip/ta-IN.json) | [ta-IN-reply.wav](tests/round_trip/ta-IN-reply.wav) |
| Telugu | `te-IN` | `Telu` | When does the Evening Lantern Festival take place? | [te-IN.json](tests/round_trip/te-IN.json) | [te-IN-reply.wav](tests/round_trip/te-IN-reply.wav) |
| Kannada | `kn-IN` | `Knda` | Where do new visitors get a village map? | [kn-IN.json](tests/round_trip/kn-IN.json) | [kn-IN-reply.wav](tests/round_trip/kn-IN-reply.wav) |
| Malayalam | `ml-IN` | `Mlym` | How often does the rope ferry cross the river? | [ml-IN.json](tests/round_trip/ml-IN.json) | [ml-IN-reply.wav](tests/round_trip/ml-IN-reply.wav) |
| Marathi | `mr-IN` | `Deva` | Where is the Riverside Tea House located? | [mr-IN.json](tests/round_trip/mr-IN.json) | [mr-IN-reply.wav](tests/round_trip/mr-IN-reply.wav) |
| Gujarati | `gu-IN` | `Gujr` | What does the village potter make with red clay? | [gu-IN.json](tests/round_trip/gu-IN.json) | [gu-IN-reply.wav](tests/round_trip/gu-IN-reply.wav) |
| Punjabi | `pa-IN` | `Guru` | When do musicians play under the banyan tree? | [pa-IN.json](tests/round_trip/pa-IN.json) | [pa-IN-reply.wav](tests/round_trip/pa-IN-reply.wav) |
| Odia | `od-IN` | `Orya` | Does the river ferry crossing cost any money? | [od-IN.json](tests/round_trip/od-IN.json) | [od-IN-reply.wav](tests/round_trip/od-IN-reply.wav) |

Combined summary: [tests/round_trip/summary.json](tests/round_trip/summary.json).

## Your key and your voice

- The key is saved on your computer, readable only by your user account and scrambled with the
  computer's ID. **Forget key** deletes it. It is never written to a log.
- Your recordings and questions go only to `api.sarvam.ai`, and recordings are never saved to disk.
  There is no other server.

## Run from source

Open the folder in Godot 4.7 and press Play. You can set `SARVAM_API_KEY` to skip the key screen.

To use your own local reference notes instead of the bundled sample set (`data/cards/sample.json`),
place a JSON file at `data/cards/local.json` (gitignored), `user://cards.json`, `cards.json` next
to the app executable, or pass its path via `APSARA_CARDS_PATH`.

To run the service and grounding checks headlessly:

```sh
godot --headless --path . --import
SARVAM_TEST_KEY=<your key> godot --headless --path . --script tests/check.gd
```

To re-run the 11-language round-trip suite:

```sh
SARVAM_API_KEY=<your key> godot --headless --path . --script tests/round_trip.gd
```

To ask recorded questions instead of using a microphone (each question clip plays before Apsara
answers), give the app 16-bit WAV files:

```sh
"Apsara Voice.app/Contents/MacOS/Apsara Voice" -- --ask=/path/to/question.wav
```

## Licence

[MIT](LICENSE). The downloads include the Godot Engine, which is also under the MIT licence.
See [godotengine.org/license](https://godotengine.org/license).
