# TinyMeet

**Vietnamese meeting notes with clickable audio evidence, built for Apple Silicon Macs.**

[Tiếng Việt](README.md) · [Setup](#setup) · [Workflow](#workflow) · [Terminal](#terminal) · [Choose a CLI model](#choose-a-cli-model) · [Privacy](#privacy) · [Development](#development)

TinyMeet is built on **[TinyASR by dkaraush](https://github.com/dkaraush/tinyasr)**. The [Blood adapter](native/asr/main.blood) calls TinyASR directly to transcribe each audio track locally and obtain word timestamps. TinyMeet uses them to link decisions and assignments back to the original audio. Qwen handles summaries and VieNeu reads the results in Vietnamese using the Trúc Ly voice.

**[Download TinyMeet 1.0.0 for Mac](https://github.com/thieung/tinymeet/releases/download/v1.0.0/TinyMeet-1.0.0-macOS-arm64.dmg)** · [SHA-256](https://github.com/thieung/tinymeet/releases/download/v1.0.0/TinyMeet-1.0.0-macOS-arm64.dmg.sha256) · [Release notes](https://github.com/thieung/tinymeet/releases/tag/v1.0.0) · Apple Silicon · macOS 15+

Version 1.0.0 restarts the release numbering and includes in-app setup for Qwen and Trúc Ly. If you used the earlier preview, quit TinyMeet and replace the application in its existing location. Keep your local data and model folders. The interface and prompts are in Vietnamese.

## Microsoft Teams and Slack Huddles

Join on your Mac. After obtaining consent, open TinyMeet and click **Bắt đầu thu**. Opening the app alone does not record. Check both meters. Headphones reduce duplicate speech. System audio includes notifications and other apps. Muting yourself in the call may leave the separate TinyMeet microphone track active. No bot joins the call.

Click **Dừng và tạo biên bản** when you leave. Transcription starts after recording stops. TinyMeet does not automatically detect calls, stop on hangup or separate individual remote speakers. To process an existing file, use **Nhập file**.

> [!IMPORTANT]
> Review the recording before relying on names, commitments or dates. The local model can miss substantial parts of long meetings. Audio channels identify sources, not individual speakers.

## Setup

### Install the disk image

1. Open the DMG, drag **TinyMeet Blood** to **Applications**, then launch it there. TinyASR transcription is bundled.
2. Choose **Tải và cài đặt** to download Qwen and Trúc Ly. Allow about 3.2 GB of downloads and 5 GB of free space. No Terminal, Homebrew, system Python or subscription is required. The app checks both engines before activation.
3. Choose **Dừng cài đặt** to stop and **Thử lại** to retry. **Để sau** skips setup and keeps transcription available. Use **Cài trên máy** to return to the installer.

The [installer](native/setup/main.blood) verifies SHA-256 hashes of [assets](assets/offline.json) from GitHub and Hugging Face and [wheels](assets/voice-requirements.txt) from PyPI. It stores private runtimes in `~/Library/Application Support/TinyMeet Blood/LocalAI/v1` and sends no meeting content. Complete installations from the previous preview remain supported.

> [!IMPORTANT]
> This ad hoc signed build lacks Apple notarization. macOS may block downloaded applications. Read [Apple's safety guidance](https://support.apple.com/en-us/102445) and keep Gatekeeper enabled.

### Optional source build

Install Xcode Command Line Tools and [Homebrew](https://brew.sh/) in its standard Apple Silicon location. ScreenCaptureKit requires macOS 15 for microphone capture. Check the target macOS version of Homebrew's Python library before distributing a build.

```sh
brew install git node llvm@20 python@3.12
git clone https://github.com/thieung/tinymeet.git
cd tinymeet
```

The app links an arm64 TinyASR library. Place a trusted `libtinyasr.a` built with `c-api`, `vi.tzf` and `silero_vad.onnx` from [this revision](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) in `~/Library/Caches/TinyMeet/tinyasr-c2e03f2-arm64` or specify a different directory with `env TINYASR_DIR="/path/to/library" zsh build.zsh`. The build verifies both model hashes.

**If you have no library yet**, this repo does not distribute a prebuilt TinyASR kit yet. A maintainer can install stable Rust through [rustup](https://rustup.rs/) and run `zsh prepare-tinyasr.zsh` once. This separate command prepares all three files in the default cache. Building and running TinyMeet with that kit requires no Rust toolchain.

```sh
zsh build.zsh
```

The build verifies the downloaded Blood 0.0.28 compiler, resolves locked packages, runs tests, signs the bundle ad hoc and installs it at `~/Applications/TinyMeet Blood.app`. The CLI can transcribe with `--local-only`. AVFoundation handles common media types. Install FFmpeg separately for additional containers.

Launch the app and select **Tải và cài đặt** to install the optional local models.

## Workflow

1. Try **Nhập file** (Import) with a short Vietnamese recording. TinyMeet uses the first audio stream. Keep the original file for playback.
2. Select a project folder and optionally enter comma-separated names. Choose **Trên máy** under **Tổng hợp bằng** for local processing. The app starts locally each time and remembers the last model for each provider.
3. To record live, obtain consent, click **Bắt đầu thu**, then grant **Microphone** and **Screen & System Audio Recording** in **System Settings → Privacy & Security**. Check both meters and use headphones to reduce echo.
4. Choose **Dừng và tạo biên bản** to stop and generate notes. Use **Dừng đọc** to stop narration or **Nghe tóm tắt và đầu việc** to hear it again. The app menu controls automatic narration.
5. Choose **Nghe lại** to review the current meeting or **Mở biên bản** to open a folder containing `meeting.json`. Click a timestamp or expand **Đối chiếu lời gốc** to inspect the evidence. Playback accounts for track offsets and starts about 350 ms early.

Project vocabulary comes from README, glossary and contributing files, plus selected Markdown under `docs/` and `knowledge/`. For extra hints, create `.tinymeet/terms.txt` in the project root with one term per line. Lines starting with `#` are comments. Only select trusted folders and keep confidential strings out of vocabulary files.

## Terminal

The example uses the DMG install location. For source builds, replace `/Applications/` with `$HOME/Applications/`. Check any existing launcher before replacing it.

```sh
mkdir -p "$HOME/.local/bin"
ln -s "/Applications/TinyMeet Blood.app/Contents/Resources/tinymeet" "$HOME/.local/bin/tinymeet-blood"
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
- [native/desktop](native/desktop/) and [native/capture](native/capture/) call AppKit, WebKit, AVFoundation and ScreenCaptureKit from Blood. The web views use JavaScript for DOM events and browser audio playback.
- [native/media](native/media/) and [native/asr](native/asr/) decode audio and call the TinyASR ABI. [local.blood](local.blood) runs Qwen through llama.cpp. [subscriptions.blood](subscriptions.blood) runs an explicitly selected subscription CLI. [speech.blood](speech.blood) prepares narration. [native/voice](native/voice/) calls VieNeu through CPython 3.12 and its dedicated environment. Network access is denied for both local inference processes.

The build runs Blood tests, CLI fixtures and WebKit checks including muted timestamp playback and simulated dual-track recording. These checks use no live inputs or subscriptions. Set `BLOOD_BIN` or `BLOOD_CC` to override compiler paths. Test live permissions separately on the target Mac. Avoid real meeting data in issues.

After verifying capture and playback, run `zsh packaging/dmg.zsh "$HOME/Applications/TinyMeet Blood.app" "$HOME/Downloads"` to package a DMG and checksum locally.

### Troubleshooting and updates

- **Capture denied after rebuilding.** Quit the app and recheck both permissions for the newly signed build. macOS may require granting them again.
- **No transcript.** Check the first audio stream and whether the file contains intelligible speech. Try WAV or M4A.
- **No summary or narration.** Choose **Cài trên máy** if setup is incomplete, then retry analysis. Check the app menu and audio output device.
- **Build target already exists.** Build to a new path with `zsh build.zsh "$HOME/Downloads/TinyMeet Blood.app"`. Quit the old version before replacing the bundle at the original installation path.
- **Uninstall.** Move the app, CLI launcher and model folder to Trash. Keep your meeting folders if you still need them.

### Credits and licensing

See [Blood](https://github.com/anomalyco/blood/releases/tag/v0.0.28), [blood-web](https://github.com/anomalyco/blood-web), [TinyASR](https://github.com/dkaraush/tinyasr), [Qwen3 GGUF](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF), [llama.cpp](https://github.com/ggml-org/llama.cpp), [VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS) and [MOSS Audio Tokenizer](https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX).

Third-party licenses apply to their respective components. See the notices for [blood-web](blood-web-LICENSE), [TinyASR](TinyASR-LICENSE) and [Silero VAD](Silero-LICENSE). The original TinyMeet code has no project license yet.
