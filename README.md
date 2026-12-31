# TinyMeet

**Biên bản cuộc họp tiếng Việt trên Mac, có mốc nghe lại từng đầu việc.**

[English](README.en.md) · [Cài đặt](#cài-đặt) · [Dùng ứng dụng](#dùng-ứng-dụng) · [CLI](#cli) · [Chọn model qua CLI](#chọn-model-qua-cli) · [Dữ liệu và quyền riêng tư](#dữ-liệu-và-quyền-riêng-tư) · [Khắc phục sự cố](#khắc-phục-sự-cố)

TinyMeet dùng **[TinyASR của dkaraush](https://github.com/dkaraush/tinyasr)** làm lõi nhận dạng tiếng Việt. TinyASR chép lời từng kênh và trả về thời gian của từng từ. TinyMeet dùng các mốc này để phát lại câu gốc bên cạnh từng đầu việc. [Mã kết nối TinyASR](native/asr/main.blood) gọi trực tiếp thư viện đã biên dịch cùng mô hình tiếng Việt và Silero VAD.

**[Tải TinyMeet 1.0.0 cho Mac](https://github.com/thieung/tinymeet/releases/download/v1.0.0/TinyMeet-1.0.0-macOS-arm64.dmg)** · [SHA-256](https://github.com/thieung/tinymeet/releases/download/v1.0.0/TinyMeet-1.0.0-macOS-arm64.dmg.sha256) · [Ghi chú phát hành](https://github.com/thieung/tinymeet/releases/tag/v1.0.0) · Apple Silicon · macOS 15+

Phiên bản 1.0.0 bắt đầu lại cách đánh số phiên bản và có trình cài Qwen, Trúc Ly ngay trong app. Nếu đã cài bản thử nghiệm trước đây, hãy thoát TinyMeet và thay ứng dụng ở cùng vị trí. Giữ nguyên thư mục dữ liệu và mô hình trên máy.

## Họp Microsoft Teams hoặc Slack Huddle

1. Vào cuộc gọi trên Mac. Mở TinyMeet, chọn thư mục dự án nếu cần và bấm **Bắt đầu thu** khi mọi người đồng ý. Chỉ mở app sẽ chưa thu. Không cần thêm bot vào cuộc họp.
2. Lần đầu, cấp quyền **Microphone** và **Screen & System Audio Recording** cho TinyMeet Blood. Nếu macOS yêu cầu mở lại app, bấm **Bắt đầu thu** lần nữa. Kiểm tra thanh **Mic** khi bạn nói và **Hệ thống** khi người khác nói.
3. Dùng tai nghe để tránh lặp lời. TinyMeet thu âm thanh toàn hệ thống, kể cả thông báo và các ứng dụng khác. Tắt tiếng các nguồn không liên quan. Khi bạn tắt mic trong Teams hoặc Slack, TinyMeet vẫn có thể thu mic riêng.
4. Chọn **Dừng và tạo biên bản** khi họp xong. TinyMeet chép lời sau khi dừng. Qwen tổng hợp nếu đã cài. Trúc Ly đọc tóm tắt và đầu việc nếu bật tự đọc. Chọn **Nghe lại** để rà từng mốc trước khi giao việc.

TinyMeet chưa tự phát hiện cuộc gọi, chưa tự dừng khi rời cuộc gọi và chưa phân biệt từng người bên phía âm thanh hệ thống. Nếu có sẵn file họp, chọn **Nhập file** thay cho thu trực tiếp.

## Kết quả mẫu

Ví dụ minh họa từ một cuộc họp giả lập.

> **Tóm tắt**<br>
> Nhóm thống nhất dùng giao diện mới cho màn hình đăng nhập.
>
> **Việc cần làm**<br>
> 00:02:18 · Lan gửi thiết kế trước thứ sáu.<br>
> 00:05:41 · Nam kiểm tra trên điện thoại vào sáng mai.

Trong giao diện thật, chọn mốc bên cạnh từng việc để nghe lại. Mở **Đối chiếu lời gốc** để xem những câu mà mô hình dùng làm căn cứ.

> [!IMPORTANT]
> Đây là bản nháp. Mô hình có thể bỏ sót việc, gán nhầm người hoặc hiểu sai thời hạn, nhất là khi họp dài hay nói chồng tiếng. Hãy kiểm tra lời gốc trước khi giao việc. "Mic" và "Hệ thống" là nguồn âm, không xác định danh tính người nói.

## Chọn cách xử lý

| Chế độ | Chép lời | Tổng hợp | Dữ liệu gửi đi khi xử lý |
| --- | --- | --- | --- |
| Mặc định | TinyASR tiếng Việt | Qwen3 4B trên máy | Không cần gửi nội dung họp |
| CLI với `--local-only` | TinyASR tiếng Việt | Bỏ qua | Không cần gửi nội dung họp |
| `--provider codex` | TinyASR tiếng Việt | Codex CLI | Lời thoại, số thứ tự và nhãn nguồn gửi cho OpenAI |
| `--provider claude` | TinyASR tiếng Việt | Claude Code | Cùng dữ liệu gửi cho Anthropic |
| `--provider gemini` | TinyASR tiếng Việt | Antigravity CLI | Cùng dữ liệu gửi cho Google |

Ứng dụng Mac dùng VieNeu-TTS v3 Turbo, giọng Trúc Ly, để đọc kết quả đã tổng hợp. CLI chỉ ghi kết quả. Nếu mô hình trên máy gặp lỗi, TinyMeet giữ lại lời thoại và không tự chuyển sang nhà cung cấp khác.

## Cài đặt

### Cài từ DMG

1. Mở DMG, kéo **TinyMeet Blood** vào **Applications** rồi mở app từ đó. TinyASR có sẵn để thu và chép lời.
2. Trên màn hình **Cài trợ lý cuộc họp**, bấm **Tải và cài đặt**. Cần mạng để tải khoảng 3,2 GB. Nên có 5 GB trống. Không cần Terminal, Homebrew, Python hệ thống hay tài khoản AI. App tự thử Qwen và giọng Trúc Ly trước khi báo sẵn sàng.
3. Có thể chọn **Dừng cài đặt** và **Thử lại**. TinyMeet kiểm tra lại các tệp đã tải. Nếu chọn **Để sau**, app vẫn thu và chép lời. Chọn **Cài trên máy** trên màn hình họp để quay lại, sau đó mở biên bản cũ và tổng hợp lại nếu cần.

Trình cài [viết bằng Blood](native/setup/main.blood) tải [các tệp đã ghim](assets/offline.json) từ GitHub và Hugging Face, cùng [các gói đã ghim](assets/voice-requirements.txt) từ PyPI. App kiểm tra SHA-256 và lưu bộ chạy riêng ở `~/Library/Application Support/TinyMeet Blood/LocalAI/v1`. Nội dung cuộc họp không được gửi đi khi cài. Nếu máy đã cài đủ các thành phần từ bản thử nghiệm, TinyMeet tiếp tục dùng bộ cũ.

> [!IMPORTANT]
> Ứng dụng ký ad hoc, chưa được Apple công chứng. macOS có thể chặn mở bản tải về. Xem [hướng dẫn của Apple](https://support.apple.com/en-us/102445). Giữ Gatekeeper hoạt động.

### Tùy chọn cho người muốn tự dựng từ mã nguồn

#### 1. Chuẩn bị máy

Dùng Mac Apple Silicon với Xcode Command Line Tools và [Homebrew](https://brew.sh/) ở `/opt/homebrew`. Ứng dụng dùng ScreenCaptureKit từ macOS 15. Cần kiểm tra bản Python của Homebrew trên phiên bản macOS đích trước khi phân phối.

```sh
brew install git node llvm@20 python@3.12
```

#### 2. Dựng ứng dụng Blood

```sh
git clone https://github.com/thieung/tinymeet.git
cd tinymeet
```

Bản dựng dùng thư viện TinyASR arm64 đã biên dịch sẵn. Thư mục mặc định là `~/Library/Caches/TinyMeet/tinyasr-c2e03f2-arm64`. Thư mục phải có `libtinyasr.a` với tính năng `c-api`, `vi.tzf` và `silero_vad.onnx` từ [bản đã ghim](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84). Nếu có bộ thư viện ở nơi khác, chạy `env TINYASR_DIR="/đường/dẫn/thư/viện" zsh build.zsh`. Chỉ dùng nguồn thư viện đáng tin cậy. Trình dựng kiểm tra SHA-256 của hai mô hình.

**Nếu chưa có thư viện**, repo chưa phân phối gói TinyASR biên dịch sẵn. Người chuẩn bị thư viện có thể cài Rust stable qua [rustup](https://rustup.rs/) và chạy `zsh prepare-tinyasr.zsh` một lần. Bước riêng này tải mã nguồn TinyASR đã ghim, biên dịch và lưu ba file vào thư mục mặc định. Khi đã có ba file, lệnh dựng app và máy chạy app đều không cần Rust.

```sh
zsh build.zsh
```

Trình dựng kiểm tra SHA-256 của gói Blood 0.0.28 khi tải về, lấy phụ thuộc đã ghim, chạy kiểm thử và đóng gói ứng dụng tại `~/Applications/TinyMeet Blood.app`. Bản thử nghiệm ký ad hoc trên máy. AppKit, ScreenCaptureKit, AVFoundation, WebKit và TinyASR được gọi trực tiếp từ Blood. Giao diện dùng blood-web, có JavaScript kết nối DOM và trình phát của trình duyệt. AVFoundation đọc các định dạng phổ biến. Có thể cài thêm `brew install ffmpeg` để thử các định dạng khác.

Mở ứng dụng vừa dựng và chọn **Tải và cài đặt** nếu muốn tổng hợp và đọc biên bản trên máy.

## Dùng ứng dụng

1. **Thử với file có sẵn.** Chọn **Nhập file** và mở một đoạn hội thoại tiếng Việt, ví dụ WAV, M4A hoặc MP4. TinyMeet dùng luồng âm thanh đầu tiên. Giữ file gốc để nghe lại.
2. **Thêm từ chuyên ngành nếu cần.** Chọn thư mục dự án và thêm tên riêng, phân cách bằng dấu phẩy. Ở mục **Tổng hợp bằng**, giữ **Trên máy** hoặc chọn nhà cung cấp và model. Xem thông báo dữ liệu ngay dưới ô chọn trước khi nhập file hoặc thu.
3. **Thu trực tiếp.** Sau khi mọi người đồng ý, chọn **Bắt đầu thu**. Trong **System Settings → Privacy & Security**, cho phép **Microphone** và **Screen & System Audio Recording** đối với TinyMeet Blood. Kiểm tra cả hai thanh mức âm. Nên dùng tai nghe để tránh tiếng vọng.
4. **Kết thúc.** Chọn **Dừng và tạo biên bản**. Khi tổng hợp xong, Trúc Ly đọc tóm tắt và từng đầu việc cùng người nhận, hạn nếu có. Chọn **Dừng đọc** hoặc **Nghe tóm tắt và đầu việc** để điều khiển. Để tắt tự đọc, bỏ chọn **Tự đọc tóm tắt và đầu việc bằng giọng Trúc Ly** trong menu TinyMeet Blood.
5. **Rà lại.** Chọn **Nghe lại** hoặc **Mở biên bản** và chọn thư mục chứa `meeting.json`. Mốc nghe bù độ lệch giữa hai kênh và phát sớm khoảng 350 ms. Dùng **Phát / Tạm dừng** trong cửa sổ nghe lại hoặc nhấn Command-P. Bắt đầu thu mới hay nghe âm thanh gốc sẽ dừng giọng đọc.

### Từ vựng dự án

TinyMeet tìm thuật ngữ trong README, CONTRIBUTING, glossary và Markdown dưới `docs/` hoặc `knowledge/`. CLI tìm dự án từ thư mục làm việc. Dùng `--no-project` để bỏ qua hoặc `--project` để chọn rõ thư mục. Khi danh sách dài, ứng dụng nghe mẫu trên máy để ưu tiên những từ liên quan.

Bạn có thể tạo `.tinymeet/terms.txt` tại thư mục gốc của dự án. Mỗi dòng là một tên hoặc cụm từ. Dòng bắt đầu bằng `#` là chú thích.

```text
# Ví dụ
An Nhiên
WebKit
kiểm thử hồi quy
```

Không đưa mật khẩu, token hoặc tài liệu nhạy cảm vào danh sách. Chỉ chọn dự án mà bạn được phép sử dụng.

## CLI

Ví dụ dưới đây dùng bản cài từ DMG. Nếu tự dựng app, thay `/Applications/` bằng `$HOME/Applications/`. Nếu đã có lệnh cũ, hãy kiểm tra đích trước khi thay liên kết.

```sh
mkdir -p "$HOME/.local/bin"
ln -s "/Applications/TinyMeet Blood.app/Contents/Resources/tinymeet" "$HOME/.local/bin/tinymeet-blood"
tinymeet-blood --help
```

Nếu dùng fish và lệnh chưa có trong PATH, chạy `fish_add_path "$HOME/.local/bin"`. Ví dụ dưới đây dùng các đường dẫn minh họa. Thay bằng file và thư mục của bạn.

```sh
tinymeet-blood open
tinymeet-blood vocab --project "$HOME/projects/demo"
tinymeet-blood import "$HOME/Downloads/hop.m4a" --no-project --local-only
tinymeet-blood import "$HOME/Downloads/hop.mp4" --project "$HOME/projects/demo" --terms "An Nhiên,WebKit"
tinymeet-blood list
tinymeet-blood latest
```

`import`, `analyze` và `recover` in đường dẫn đến `minutes.md`. Có thể dùng `--out DIR` để đổi thư mục cha. `list` và `latest` chỉ tìm trong thư mục mặc định. Ví dụ với **fish** để tổng hợp lại mà không chép lời lần nữa, rồi xuất HTML.

```fish
set minutes (tinymeet-blood latest)
tinymeet-blood analyze "$minutes"
tinymeet-blood review (tinymeet-blood latest) > "$HOME/Downloads/tinymeet-review.html"
```

`analyze` tạo bản mới. Nếu lần thu trước bị gián đoạn, giữ các file WAV và `capture.json` trong cùng thư mục. Thử khôi phục bằng `tinymeet-blood recover "/path/to/recording-folder"`. Kiểm tra cảnh báo nếu thiếu một kênh hoặc mốc đồng bộ.

### Chọn model qua CLI

TinyMeet luôn mở ở chế độ **Trên máy**. Khi chọn nhà cung cấp, ứng dụng nhớ model gần nhất của từng bên. Lựa chọn nhà cung cấp có hiệu lực cho đến khi bạn đổi hoặc thoát. Để thử model khác trên lời thoại đã lưu, mở biên bản, về cửa sổ chính, chọn model rồi bấm **Tổng hợp lại với…**. Bản mới được lưu riêng.

Cài CLI chính thức vào `~/.local/bin`, `/opt/homebrew/bin` hoặc `/usr/local/bin`. Đăng nhập ở terminal trước khi dùng. Chỉ cần CLI của nhà cung cấp bạn chọn.

| Nhà cung cấp | Đăng nhập và kiểm tra | Ví dụ model |
| --- | --- | --- |
| [Codex](https://learn.chatgpt.com/docs/auth) | `codex login` qua ChatGPT, `codex login status` | `gpt-6.3-astra` |
| [Claude Code](https://code.claude.com/docs/en/authentication) | `claude auth login` qua Claude, `claude auth status` | `opus`, `sonnet`, `haiku` |
| [Gemini qua Antigravity](https://antigravity.google/docs/cli/reference/) | `agy login` qua Google, `agy usage`, `agy models` | `gemini-4-neon-high`, `gemini-4-carbon-high` |

Dùng `--provider` để chọn dịch vụ và `--model` để chọn đúng mã model trong danh sách. Hai tùy chọn này dùng được với `import`, `analyze` và `recover`. Bỏ cả hai để dùng Qwen trên máy. Muốn chỉ chép lời, dùng `--local-only`.

**1. Xem danh sách và kiểm tra đầu vào.** Trong fish, lưu đường dẫn một lần để các lần so sánh dùng cùng bản chép lời. Kiểm tra đường dẫn trước khi gửi nội dung họp.

```fish
tinymeet-blood models
set minutes (tinymeet-blood latest)
echo "$minutes"
```

**2. Chọn một lệnh.** Mỗi lệnh dưới đây gửi lời thoại cho đúng nhà cung cấp được chọn và tạo biên bản mới. Không cần nhập khóa API.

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

**Với file mới**, có thể chọn model ngay khi nhập. Ví dụ sau chép lời trên máy rồi gửi lời thoại cho Claude Opus.

```fish
tinymeet-blood import "$HOME/Downloads/hop.m4a" --no-project --provider claude --model opus
```

- `models` liệt kê cấu hình TinyMeet hỗ trợ. Khả năng dùng từng model phụ thuộc gói, phiên bản CLI và hạn mức. Bỏ `--model` để dùng mục đầu tiên của nhà cung cấp. `--codex` là tên tắt của `--provider codex`. Không kết hợp `--provider` hoặc `--model` với `--local-only`.
- `meeting.json` lưu `engine`, `requested_model`, `analysis_model` và `analysis_seconds`. Với bí danh như `opus`, TinyMeet ghi phiên bản khi CLI báo đúng một model. Nếu CLI không trả phiên bản, trường này dùng tên đã yêu cầu.
- TinyMeet kiểm tra đăng nhập, chỉ truyền một số biến môi trường hệ thống và không truyền khóa API. Gemini dùng `agy` với tùy chọn dùng thêm AI credits bị tắt cho lượt chạy. Các dịch vụ vẫn tiêu hao hạn mức thuê bao. Kiểm tra cài đặt tính phí vượt hạn mức ở tài khoản hoặc tổ chức trước khi chạy.
- Nếu CLI chưa đăng nhập đúng loại tài khoản hoặc không trả JSON hợp lệ, TinyMeet giữ lời thoại, ghi cảnh báo và không chuyển nhà cung cấp. Đọc `analysis` và `warnings` để biết kết quả. Mỗi CLI có chính sách riêng về lịch sử và lưu giữ dữ liệu.

## Dữ liệu và quyền riêng tư

Mỗi cuộc họp thường có một thư mục trong `~/Documents/TinyMeet/`. Hãy kiểm tra cài đặt đồng bộ Documents của macOS nếu bạn cần giữ dữ liệu trên một máy duy nhất.

| Tệp | Nội dung |
| --- | --- |
| `minutes.md` | Bản nháp, công việc, quyết định, điều còn mở, lời thoại |
| `transcript.md` | Lời thoại theo thời gian và kênh âm |
| `meeting.json` | Câu, thời gian, nguồn, đường dẫn gốc, thuật ngữ, kết quả, cảnh báo |
| `review.html` | Trang nghe lại cục bộ. Đặt cạnh file âm thanh hoặc dùng **Chọn lại** |
| `mic.wav`, `system.wav`, `capture.json` | Hai kênh âm và thông tin đồng bộ khi thu trực tiếp |
| `transcription.json` | Bản chép tạm để phục hồi khi bị ngắt giữa chừng |

- Đọc `analysis` trong JSON khi tự động hóa. `complete` là đã tổng hợp, `local` là chỉ chép lời, `failed` là tổng hợp lỗi. Khi dùng Qwen thành công, `analysis` là `complete` và `engine` là `Qwen`. Không suy ra cuộc họp không có việc chỉ vì danh sách trống.
- `items[].evidence` trỏ đến `segments` với số thứ tự bắt đầu từ 1. Kiểm tra cả `warnings`. Không nên chỉ dựa vào mã thoát của CLI.
- ScreenCaptureKit lấy mic và âm thanh hệ thống, có thể bao gồm tiếng của ứng dụng khác. TinyMeet không lưu video màn hình. Tệp âm thanh nhập được tham chiếu ở vị trí gốc.
- Tiến trình Qwen và VieNeu bị chặn truy cập mạng khi chạy. Nếu chọn một dịch vụ qua CLI, TinyMeet không đính kèm bản ghi hay tài liệu dự án. Nội dung được nói trong cuộc họp vẫn có thể xuất hiện trong lời thoại gửi đi.
- Các file đầu ra có thể chứa dữ liệu riêng tư. Kiểm tra trước khi chia sẻ, kể cả HTML và JSON. Khi báo lỗi, hãy dùng ví dụ giả lập.

## Khắc phục sự cố

| Triệu chứng | Cách xử lý |
| --- | --- |
| macOS từ chối thu sau khi dựng lại | Thoát app, kiểm tra đúng TinyMeet Blood trong cả hai mục quyền, tắt rồi bật lại quyền của app nếu cần, sau đó mở lại. |
| Không chép được file | Thử WAV hoặc M4A có giọng nói. Cài FFmpeg nếu AVFoundation không hỗ trợ định dạng. Kiểm tra luồng âm đầu tiên của video. |
| Có lời thoại nhưng chưa có tóm tắt | Chọn **Cài trên máy** nếu chưa cài Qwen. Sau đó mở biên bản, chọn **Trên máy** rồi tổng hợp lại. |
| Không nghe Trúc Ly | Kiểm tra thiết bị đầu ra, tùy chọn tự đọc và trạng thái `complete`. Thử nút nghe tóm tắt. |
| Mốc nghe không phát | Kiểm tra đường dẫn file gốc. Trong trình duyệt, chọn lại file nếu đã đổi vị trí. Trình duyệt và macOS có thể hỗ trợ các codec khác nhau. |
| Trình dựng báo đã có app | Trình dựng không ghi đè. Dựng sang đường dẫn mới bằng `zsh build.zsh "$HOME/Downloads/TinyMeet Blood.app"`. |

## Phát triển và kiểm thử

| Thành phần | Mã nguồn |
| --- | --- |
| Điều phối, lưu dữ liệu, kiểm tra dẫn chứng | [main.blood](main.blood), [model.blood](model.blood) |
| Nguồn âm và từ vựng | [host.blood](host.blood), [vocab.blood](vocab.blood) |
| Giao diện blood-web và HTML | [desktop.blood](desktop.blood), [pages.blood](pages.blood), [assets](assets/) |
| Cửa sổ Mac, thu âm, nghe lại | [native/desktop](native/desktop/), [native/capture](native/capture/) |
| Giải mã và nhận dạng | [native/media](native/media/), [native/asr](native/asr/) |
| Qwen, lời đọc và VieNeu | [local.blood](local.blood), [speech.blood](speech.blood), [native/voice](native/voice/) |
| CLI thuê bao và model | [subscriptions.blood](subscriptions.blood), [providers.json](assets/providers.json) |

`zsh build.zsh` chạy kiểm thử Blood, kiểm tra giao diện WebKit, thời gian hai kênh, phát lại ở âm lượng bằng 0 và các CLI giả lập. Không thu mic hoặc gọi nhà cung cấp trong các kiểm thử này. Các biến `BLOOD_BIN` và `BLOOD_CC` cho phép chọn compiler. Trình cài tích hợp chuẩn bị CPython 3.12 riêng cho VieNeu. Tiến trình tạo giọng chạy với mạng bị chặn. Qwen dùng llama.cpp cùng giới hạn mạng.

Sau khi thử thu và nghe lại thành công, có thể tạo DMG bằng `zsh packaging/dmg.zsh "$HOME/Applications/TinyMeet Blood.app" "$HOME/Downloads"`. Trình đóng gói kiểm tra kiến trúc và chữ ký, tạo file SHA-256, không tự đăng bản phát hành.

Để kiểm tra thủ công, nhập một file ngắn có hai người nhận hai việc và một hạn rõ ràng. Đối chiếu người, hạn, mốc và lời gốc. Thử dừng đọc rồi nghe lại. Kiểm tra riêng trường hợp không có đầu việc và trường hợp mất một nguồn thu.

Để cập nhật, thoát ứng dụng và thay gói ở đúng vị trí trước đó. Kiểm tra lại quyền thu sau khi cập nhật. Để gỡ, chuyển app, lệnh `~/.local/bin/tinymeet-blood` và thư mục mô hình vào Thùng rác. Giữ thư mục biên bản nếu còn cần.

## Nguồn và giấy phép

- [Blood](https://github.com/anomalyco/blood/releases/tag/v0.0.28) và [blood-web](https://github.com/anomalyco/blood-web/tree/423c15a8ccf97de23b2a6db472fd9088d42d9a9e) · [Giấy phép blood-web](blood-web-LICENSE)
- [TinyASR](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) · [Giấy phép TinyASR](TinyASR-LICENSE) · [Giấy phép Silero VAD](Silero-LICENSE)
- [Qwen3 4B Instruct GGUF](https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF), [llama.cpp](https://github.com/ggml-org/llama.cpp), [VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS), [VieNeu v3 Turbo](https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo), [MOSS Audio Tokenizer](https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano-ONNX)

Mỗi thành phần bên thứ ba có điều khoản riêng. Hiện chưa có giấy phép riêng cho phần mã do dự án TinyMeet viết.
