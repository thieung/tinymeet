# TinyMeet

**Vietnamese meeting notes with clickable audio evidence, built for Apple Silicon Macs.**

[Tiếng Việt](README.md) · [Setup](#setup) · [Workflow](#workflow) · [Terminal](#terminal) · [Choose a CLI model](#choose-a-cli-model) · [Privacy](#privacy) · [Development](#development)

TinyMeet records microphone and system audio on separate tracks or transcribes an existing file. It drafts a summary, decisions, open questions and action items. Select a timestamp to replay the original audio. The desktop app can also read the summary and assignments aloud in Vietnamese using the Trúc Ly voice.

The app is called **TinyMeet Blood** on macOS. Its interface and prompts are in Vietnamese. This is an experimental source build for **macOS 15 or later on Apple Silicon**. Once the models are installed, the default workflow runs on your Mac without an AI subscription or API key.

> [!IMPORTANT]
> Review the recording before relying on names, commitments or dates. The local model can miss substantial parts of long meetings. Audio channels identify sources, not individual speakers.

## Setup

Install Xcode with its command line tools, [Homebrew](https://brew.sh/) in the standard Apple Silicon location, and stable Rust using [rustup](https://rustup.rs/). Verify that `xcrun swiftc --version` and `rustup run stable cargo --version` work. Initial setup needs internet access.

```sh
brew install git node llvm@20 ffmpeg python@3.12
git clone https://github.com/thieung/tinymeet.git
cd tinymeet
zsh build.zsh
```

The build checks the downloaded Blood 0.0.28 compiler, resolves the locked dependencies, runs tests, builds TinyASR from a pinned revision and signs the app locally. It installs at `~/Applications/TinyMeet Blood.app`. The CLI can now transcribe with `--local-only`.

For local summaries and speech synthesis, install the remaining dependencies. Allow about 3.1 GiB for the models and Python environment, plus space for downloads and recordings.

```sh
brew install llama.cpp uv
zsh install-offline.zsh
open "$HOME/Applications/TinyMeet Blood.app"
```

The installer uses `~/Library/Application Support/TinyMeet Blood`, verifies the Qwen checksum and pins the VieNeu and MOSS revisions. No background model server is required.

## Workflow

1. Try **Nhập file** (Import) with a short Vietnamese recording. TinyMeet uses the first audio stream. Keep the original file for playback.
2. Select a project folder and optionally enter comma-separated names. Choose **Trên máy** under **Tổng hợp bằng** for local processing. The app starts locally each time and remembers the last model for each provider.
3. To record live, obtain consent, click **Bắt đầu thu**, then grant **Microphone** and **Screen & System Audio Recording** in **System Settings → Privacy & Security**. Check both meters and use headphones to reduce echo.
4. Choose **Dừng và tạo biên bản** to stop and generate notes. Use **Dừng đọc** to stop narration or **Nghe tóm tắt và đầu việc** to hear it again. The app menu controls automatic narration.
5. Choose **Nghe lại** to review the current meeting or **Mở biên bản** to open a folder containing `meeting.json`. Click a timestamp or expand **Đối chiếu lời gốc** to inspect the evidence. Playback accounts for track offsets and starts about 350 ms early.

Project vocabulary comes from README, glossary and contributing files, plus selected Markdown under `docs/` and `knowledge/`. For extra hints, create `.tinymeet/terms.txt` in the project root with one term per line. Lines starting with `#` are comments. Only select trusted folders and keep confidential strings out of vocabulary files.

## Terminal

Run the launcher from the repository or install it in a directory on your PATH.

```sh
mkdir -p "$HOME/.local/bin"
install -m 755 tinymeet-blood "$HOME/.local/bin/tinymeet-blood"
tinymeet-blood --help
```

Adapt the example paths to your files. The CLI prints the path to the generated Markdown and does not play narration.

```sh
tinymeet-blood open
tinymeet-blood vocab --project "$HOME/projects/demo"
tinymeet-blood import "$HOME/Downloads/meeting.m4a" --no-project --local-only
tinymeet-blood import "$HOME/Downloads/meeting.mp4" --project "$HOME/projects/demo" --terms "WebKit,An Nhiên"
tinymeet-blood list
tinymeet-blood latest
```

Use `--out DIR` to choose a different parent folder. `list` and `latest` only search the default location. To rerun analysis without decoding the recording again, use the saved folder or its `minutes.md`. These examples use fish shell syntax.

```fish
set minutes (tinymeet-blood latest)
tinymeet-blood analyze "$minutes"
tinymeet-blood review (tinymeet-blood latest) > "$HOME/Downloads/tinymeet-review.html"
```

If capture was interrupted, keep the WAV tracks and `capture.json` together and run `tinymeet-blood recover "/path/to/recording-folder"`. Check the warnings for missing tracks and timing information.

## Privacy

| Mode | Processing | Network use for meeting content |
| --- | --- | --- |
| Default | TinyASR → Qwen3 4B → optional VieNeu speech in the app | Local |
| `--local-only` | TinyASR transcription only | Local |
| `--provider codex` | Codex CLI with a ChatGPT login | Sends numbered transcript segments and source labels to OpenAI |
| `--provider claude` | Claude Code with a Claude subscription | Same payload sent to Anthropic |
| `--provider gemini` | Antigravity CLI with a Google account | Same payload sent to Google |

### Choose a CLI model

Install the chosen CLI in `~/.local/bin`, `/opt/homebrew/bin` or `/usr/local/bin`. Sign in with [Codex](https://learn.chatgpt.com/docs/auth) using `codex login`, [Claude Code](https://code.claude.com/docs/en/authentication) using `claude auth login`, or [Antigravity](https://antigravity.google/docs/cli/reference/) using `agy login`. Check the account with `codex login status`, `claude auth status` or `agy usage`.

In the app, choose a provider and model before importing or recording. To reuse a saved transcript, open the meeting, return to the main window, change models and select **Tổng hợp lại với…**. The provider stays selected until changed or the app closes. Each analysis creates a separate result.

Use `--provider` to select a service and `--model` for an exact model ID. Both flags work with `import`, `analyze` and `recover`. Omit both for on-device Qwen, or use `--local-only` for transcription alone.

**1. List models and check the input.** In fish, save the path once so repeated comparisons use the same transcript. Check the printed path before sending meeting content.

```fish
tinymeet-blood models
set minutes (tinymeet-blood latest)
echo "$minutes"
```

**2. Pick one command.** Each command sends the transcript to the selected service and creates a new set of notes. No API key is required.

**Claude Code · Sonnet**

```fish
tinymeet-blood analyze "$minutes" --provider claude --model sonnet
```

**Gemini · Neon High**

```fish
tinymeet-blood analyze "$minutes" --provider gemini --model gemini-4-neon-high
```

**Codex · GPT-6.3 Astra**

```fish
tinymeet-blood analyze "$minutes" --provider codex --model gpt-6.3-astra
```

**For a new recording**, choose a model at import time. This example transcribes locally and sends the transcript to Claude Opus.

```fish
tinymeet-blood import "$HOME/Downloads/meeting.m4a" --no-project --provider claude --model opus
```

The model list is a supported catalog. Your plan and CLI version determine availability. The first entry is the default for each provider. `--codex` remains an alias for `--provider codex`. Neither provider nor model flags can be combined with `--local-only`.

TinyMeet checks CLI account status, passes an allowlist of environment variables without API keys and disables Google AI credit overages for this session. Requests count against subscription limits. Check any organization or account overage settings separately. No automatic fallback occurs. Provider CLIs may retain their own history.

TinyMeet does not attach recordings or project documents to the CLI request. Spoken information is part of the transcript. System audio can include other applications. The recorder does not save screen video. Check macOS Documents syncing if you require device-only storage.

Each session lives under `~/Documents/TinyMeet/` by default.

| File | Contents |
| --- | --- |
| `minutes.md`, `transcript.md` | Draft minutes and timestamped transcript |
| `meeting.json` | Source paths, vocabulary, segments, timing, analysis, items and warnings |
| `review.html` | Local review page. Keep audio alongside the HTML or reselect the files |
| `mic.wav`, `system.wav`, `capture.json` | Live capture tracks and synchronization metadata |
| `transcription.json` | Temporary recovery data during processing |

Check `analysis` in JSON, even after a successful CLI exit. `complete` means analysis ran, `local` means transcript only, and `failed` means analysis failed. Check `engine`, `requested_model`, `analysis_model` and `analysis_seconds`. The resolved name defaults to the requested one if the CLI does not report a unique version. Evidence IDs in `items[].evidence` refer to one-based segment positions. An empty array may simply mean the model missed something. Keep transcripts, JSON and HTML private unless you intend to share their contents.

## Development

- [main.blood](main.blood), [model.blood](model.blood), [host.blood](host.blood) and [vocab.blood](vocab.blood) implement orchestration, evidence checks, audio processing and vocabulary selection.
- [desktop.blood](desktop.blood) and [pages.blood](pages.blood) render the desktop and review views with blood-web.
- [mac/](mac/) contains the WebKit and ScreenCaptureKit integration, audio playback and TinyASR C bridge. [assets/offline.py](assets/offline.py) runs Qwen and VieNeu through the network-restricted [launcher](assets/offline.zsh).

Run `python3 -B -m unittest discover -s tests` for the Python tests. The build also runs Blood tests, checks JavaScript syntax and verifies the app signature. Set `BLOOD_BIN` or `BLOOD_CC` to override compiler paths. To smoke-test, use synthetic audio with two assignments and verify the audio cues, owners, deadlines, stop and replay controls. Avoid real meeting data in issues.

### Troubleshooting and updates

- **Capture denied after rebuilding.** Quit the app and recheck both permissions for the newly signed build. macOS may require granting them again.
- **No transcript.** Check FFmpeg, the first audio stream and whether the file contains intelligible speech. Try WAV or M4A.
- **No summary or narration.** Verify `/opt/homebrew/bin/llama-completion`, rerun the model installer and retry analysis. Check the app menu and audio output device.
- **Build target already exists.** Build to a new path with `zsh build.zsh "$HOME/Downloads/TinyMeet Blood.app"`. Quit the old version before replacing the bundle under `~/Applications`, where the launcher expects it.
- **Uninstall.** Move the app, CLI launcher and model folder to Trash. Keep your meeting folders if you still need them.

### Credits and licensing

See [Blood](https://github.com/anomalyco/blood/releases/tag/v0.0.28), [blood-web](https://github.com/anomalyco/blood-web), [TinyASR](https://github.com/dkaraush/tinyasr), [Qwen3 GGUF](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF), [llama.cpp](https://github.com/ggml-org/llama.cpp), [VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS) and [MOSS Audio Tokenizer](https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX).

Third-party licenses apply to their respective components. See the notices for [blood-web](blood-web-LICENSE), [TinyASR](TinyASR-LICENSE) and [Silero VAD](Silero-LICENSE). The original TinyMeet code has no project license yet.
