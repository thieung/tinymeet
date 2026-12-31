import AVFoundation
import AppKit
import UniformTypeIdentifiers
import WebKit

let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
  "Documents/TinyMeet")
let resources = Bundle.main.resourceURL!
func invoke(_ args: [String]) throws -> String {
  let p = Process()
  let pipe = Pipe()
  let log = FileManager.default.temporaryDirectory.appendingPathComponent("tm-" + UUID().uuidString)
  guard
    FileManager.default.createFile(
      atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600])
  else { throw Problem("Không tạo được file tạm.") }
  defer { try? FileManager.default.removeItem(at: log) }
  let errors = try FileHandle(forWritingTo: log)
  defer { try? errors.close() }
  p.executableURL = resources.appendingPathComponent("tinymeet")
  p.arguments = [resources.path] + args
  p.standardOutput = pipe
  p.standardError = errors
  try p.run()
  let data = pipe.fileHandleForReading.readDataToEndOfFile()

  p.waitUntilExit()
  guard p.terminationStatus == 0 else {
    let err = try Data(contentsOf: log)
    throw Problem(
      err.isEmpty
        ? "TinyMeet dừng khi xử lý. Kiểm tra dữ liệu đầu vào."
        : String(decoding: err, as: UTF8.self))
  }
  return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}
@MainActor
final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate,
  WKScriptMessageHandler, AVAudioPlayerDelegate
{
  var win: NSWindow!
  var web: WKWebView!
  var review: NSWindow?
  var page: WKWebView?
  var current: URL?
  var streams: [URL] = []
  var player: AVAudioPlayer?
  private let reader = Reader()
  var voiceEnabled: Bool {
    get { defaults.object(forKey: "trucLy") as? Bool ?? true }
    set { defaults.set(newValue, forKey: "trucLy") }
  }
  @objc func toggleVoice(_ sender: NSMenuItem) {
    voiceEnabled.toggle()
    sender.state = voiceEnabled ? .on : .off
    if !voiceEnabled { reader.stop() }
    update()
  }
  func readReport() {
    guard let dir = current, !retry, phase == "idle", capture == nil else { return }
    player?.pause()
    do {
      try reader.read(dir) { [weak self] ok in
        guard let self else { return }
        if !ok { self.message += "\nKhông tạo được giọng Trúc Ly. Biên bản vẫn được giữ trên máy." }
        self.update()
      }
    } catch {
      message += "\nKhông khởi động được giọng đọc trên máy."
    }
  }
  var clock: Timer?
  var capture: Capture?
  var phase = "idle", message = "", terms = ""
  var start = Date(), retry = false
  let defaults = UserDefaults.standard
  // A new app session starts on-device. Remember only the model per provider.
  private var provider = "qwen"
  private var model = "Qwen3-4B"
  private var catalog: [[String: Any]] = []
  private func setChoice(_ id: String, _ requested: String? = nil) -> Bool {
    guard let entry = catalog.first(where: { $0["id"] as? String == id }),
      let models = entry["models"] as? [String], let first = models.first
    else { return false }
    if let requested, !models.contains(requested) { return false }
    let key = "model." + id
    let preferred = requested ?? defaults.string(forKey: key) ?? first
    provider = id
    model = models.contains(preferred) ? preferred : first
    defaults.set(model, forKey: key)
    return true
  }
  var project: String {
    get { defaults.string(forKey: "project") ?? "" }
    set { defaults.set(newValue, forKey: "project") }
  }
  func view(_ key: String) -> WKWebView {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .nonPersistent()
    c.userContentController.add(self, name: key)
    let view = WKWebView(frame: .zero, configuration: c)
    view.navigationDelegate = self
    return view
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    decisionHandler(action.request.url?.scheme == "about" ? .allow : .cancel)
  }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    if webView === web { update() }
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    web = view("native")
    win = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 594, height: 726),
      styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
    )
    win.minSize = NSSize(width: 456, height: 498)
    win.contentView = web
    win.title = "TinyMeet Blood"
    win.isReleasedWhenClosed = false
    win.delegate = self
    win.center()
    win.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    do {
      let defs = try Data(contentsOf: resources.appendingPathComponent("providers.json"))
      catalog = try JSONSerialization.jsonObject(with: defs) as? [[String: Any]] ?? []
      guard setChoice("qwen") else { throw Problem("Không có danh sách model.") }
      web.loadHTMLString(try invoke(["home"]), baseURL: nil)
    } catch {
      NSAlert(error: error).runModal()
    }
  }
  func update() {
    let data: [String: Any] = [
      "canSpeak": current != nil && phase == "idle" && !retry, "reading": reader.active,
      "phase": phase,
      "message": reader.active ? "Trúc Ly đang đọc tóm tắt và đầu việc…\n" + message : message,
      "terms": terms, "catalog": catalog, "provider": provider, "model": model,
      "project": project.isEmpty ? "" : URL(fileURLWithPath: project).lastPathComponent,
      "ready": current != nil && phase == "idle", "retry": retry && phase == "idle",
    ]
    web.callAsyncJavaScript(
      "show(s)", arguments: ["s": data], in: nil, in: .page, completionHandler: nil)
  }
  func fail(_ error: Error) {
    phase = "idle"
    message = error.localizedDescription
    update()
  }
  func panel(directory: Bool, history: Bool = false) -> URL? {
    let p = NSOpenPanel()
    p.canChooseDirectories = directory
    p.canChooseFiles = !directory
    if history {
      p.directoryURL = root
      p.message = "Chọn thư mục cuộc họp đã lưu."
    }
    if !directory { p.allowedContentTypes = [.audio, .movie, .audiovisualContent] }
    p.prompt = history ? "Mở biên bản" : directory ? "Dùng project" : "Chép lời"
    return p.runModal() == .OK ? p.url : nil
  }
  func userContentController(_ controller: WKUserContentController, didReceive msg: WKScriptMessage)
  {
    guard msg.frameInfo.isMainFrame, let d = msg.body as? [String: Any] else { return }
    if msg.name == "seek", msg.webView === page, let i = d["index"] as? Int,
      let ms = d["ms"] as? Int, streams.indices.contains(i), ms >= 0
    {
      do {
        reader.stop()
        update()
        player?.stop()
        let a = try AVAudioPlayer(contentsOf: streams[i])
        a.currentTime = min(a.duration, Double(ms) / 1000)
        a.delegate = self
        guard a.play() else { throw Problem("Không thể phát âm thanh.") }
        player = a
        status(
          "Đang phát · " + streams[i].lastPathComponent + " · "
            + String(format: "%.2f giây", a.currentTime))
      } catch { status("Không mở được audio gốc. Kiểm tra vị trí và định dạng file.") }
      return
    }
    guard msg.webView === web, let action = d["action"] as? String else { return }
    if action == "stop" {
      stop()
      return
    }
    guard phase == "idle" else { return }
    terms = d["terms"] as? String ?? ""
    guard let selected = d["provider"] as? String,
      setChoice(selected, d["model"] as? String)
    else {
      fail(Problem("Hãy chọn lại nhà cung cấp và model."))
      return
    }
    switch action {
    case "clear": project = ""
    case "project": if let url = panel(directory: true) { project = url.path }
    case "folder":
      try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      NSWorkspace.shared.open(current ?? root)
    case "choose": if let url = panel(directory: false) { work("import", url) }
    case "record": begin()
    case "speak": readReport()
    case "silence": reader.stop()
    case "retry": if let dir = current { work("analyze", dir) }
    case "history": if let dir = panel(directory: true, history: true) { openReview(dir) }
    case "review": if let dir = current { openReview(dir) }
    default: break
    }
    update()
  }
  func work(_ operation: String, _ file: URL) {
    reader.stop()
    if operation != "analyze" {
      current = nil
      retry = false
    }
    phase = "working"
    message =
      operation == "analyze"
      ? "Đang tổng hợp lại với \(model)…"
      : "Đang chép lời và tổng hợp với \(model)…"
    update()
    let args =
      [operation, file.path]
      + (operation == "analyze"
        ? []
        : ["--terms", terms] + (project.isEmpty ? ["--no-project"] : ["--project", project]))
      + ["--provider", provider, "--model", model]
    Task {
      do {
        let path = try await Task.detached { try invoke(args) }.value
        let dir = URL(fileURLWithPath: path).deletingLastPathComponent()
        let data = try metadata(dir)
        let count = (data["items"] as? [[String: Any]] ?? []).filter {
          $0["kind"] as? String == "action"
        }.count
        retry = (data["analysis"] as? String) != "complete"
        current = dir
        let warnings = data["warnings"] as? [String] ?? []
        let engine = data["analysis_model"] as? String ?? model
        message = ([retry ? "Đã chép lời" : "\(engine) · \(count) đầu việc cần rà"] + warnings)
          .joined(
            separator: "\n")
        phase = "idle"
        if voiceEnabled && !retry && player?.isPlaying != true { readReport() }
        update()
      } catch { fail(error) }
    }
  }
  func metadata(_ dir: URL) throws -> [String: Any] {
    guard
      let data = try JSONSerialization.jsonObject(
        with: Data(contentsOf: dir.appendingPathComponent("meeting.json"))) as? [String: Any]
    else { throw Problem("Thiếu dữ liệu buổi họp.") }
    return data
  }
  func begin() {
    reader.stop()
    phase = "starting"
    message = "Đang kết nối mic và hệ thống…"
    retry = false
    current = nil
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd_HHmmss"
    let dir = root.appendingPathComponent(
      f.string(from: Date()) + "-" + UUID().uuidString.prefix(6))
    let c = Capture(dir)
    capture = c
    c.failure = { [weak self] _ in Task { @MainActor in self?.stop() } }
    Task {
      do {
        try FileManager.default.createDirectory(
          at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try await c.start()
        start = Date()
        phase = "recording"
        message = ""
        update()
        clock = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
          Task { @MainActor in self?.tick() }
        }
        if !c.queue.sync(execute: { c.warning.isEmpty }) { stop() }
      } catch {
        capture = nil
        _ = dir.path.withCString { rmdir($0) }
        fail(
          Problem(
            "Không bắt đầu được. Kiểm tra quyền Microphone và Screen & System Audio Recording của TinyMeet Blood.\n"
              + error.localizedDescription))
      }
    }
  }
  func tick() {
    guard let c = capture else { return }
    let (m, s) = c.levels()
    let t = Int(Date().timeIntervalSince(start))
    web.callAsyncJavaScript(
      "meter(m,s,t)",
      arguments: ["m": sqrt(m), "s": sqrt(s), "t": String(format: "%02d:%02d", t / 60, t % 60)],
      in: nil, in: .page, completionHandler: nil)
  }
  func stop() {
    guard phase == "recording", let c = capture else { return }
    clock?.invalidate()
    clock = nil
    phase = "stopping"
    message = "Đang lưu…"
    update()
    Task {
      do {
        try await c.finish()
        work("recover", c.dir)
      } catch { fail(error) }
      capture = nil
    }
  }
  nonisolated func audioPlayerDidFinishPlaying(_ ended: AVAudioPlayer, successfully flag: Bool) {
    Task { @MainActor in
      if self.player === ended { self.status(flag ? "Đã phát xong" : "Phát lại bị gián đoạn") }
    }
  }
  func status(_ text: String) {
    page?.callAsyncJavaScript(
      "playbackStatus(text)", arguments: ["text": text], in: nil, in: .page, completionHandler: nil)
  }
  @objc func pause() {
    guard let p = player else { return }
    if p.isPlaying {
      p.pause()
      status("Tạm dừng")
    } else {
      reader.stop()
      update()
      p.play()
      status("Đang phát")
    }
  }
  func openReview(_ dir: URL) {
    reader.stop()
    current = nil
    retry = false
    do {
      let data = try metadata(dir)
      let paths = (data["inputs"] as? [[Any]] ?? []).compactMap {
        $0.count == 3 ? ($0[1] as? String) : nil
      }
      guard !paths.isEmpty,
        paths.allSatisfy({
          $0.hasPrefix("/")
            && [
              "wav", "m4a", "aif", "aiff", "mov", "mp3", "mp4", "caf", "flac", "aac", "opus",
              "webm", "mkv",
            ].contains(URL(fileURLWithPath: $0).pathExtension.lowercased())
        })
      else { throw Problem("Không có nguồn âm thanh phù hợp.") }
      let html = try invoke(["review", dir.path])
      review?.close()
      streams = paths.map { URL(fileURLWithPath: $0) }
      let w = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 816, height: 690),
        styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
        defer: false)
      w.title = "TinyMeet Blood · Nghe lại"
      w.isReleasedWhenClosed = false
      w.delegate = self
      let bar = NSTitlebarAccessoryViewController()
      bar.view = NSButton(title: "Phát / Tạm dừng", target: self, action: #selector(pause))
      bar.layoutAttribute = .right
      w.addTitlebarAccessoryViewController(bar)
      let v = view("seek")
      w.contentView = v
      page = v
      review = w
      w.center()
      w.makeKeyAndOrderFront(nil)
      v.loadHTMLString(html, baseURL: nil)
      current = dir
      retry = (data["analysis"] as? String) != "complete"
      message = dir.lastPathComponent
    } catch { fail(error) }
  }
  func windowWillClose(_ n: Notification) {
    if n.object as? NSWindow === review {
      player?.stop()
      player = nil
      page?.configuration.userContentController.removeScriptMessageHandler(forName: "seek")
      page = nil
      review = nil
    } else if n.object as? NSWindow === win {
      reader.stop()
      review?.close()
    }
  }
  func applicationWillTerminate(_ notification: Notification) { reader.stop() }
  func windowShouldClose(_ w: NSWindow) -> Bool { w !== win || phase == "idle" }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    phase == "idle" ? .terminateNow : .terminateCancel
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
@main struct TinyMeetMain {
  @MainActor static func main() {
    umask(0o077)
    let app = NSApplication.shared
    let delegate = Delegate()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    let menu = NSMenu()
    let item = menu.addItem(withTitle: "TinyMeet", action: nil, keyEquivalent: "")
    item.submenu = NSMenu()
    let voice = NSMenuItem(
      title: "Tự đọc tóm tắt và đầu việc bằng giọng Trúc Ly",
      action: #selector(Delegate.toggleVoice(_:)),
      keyEquivalent: "")
    voice.target = delegate
    voice.state = delegate.voiceEnabled ? .on : .off
    item.submenu?.addItem(voice)
    item.submenu?.addItem(.separator())
    item.submenu?.addItem(
      withTitle: "Thoát TinyMeet", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    let edit = menu.addItem(withTitle: "Sửa", action: nil, keyEquivalent: "")
    edit.submenu = NSMenu(title: "Sửa")
    for (label, action, key) in [
      ("Cắt", "cut:", "x"), ("Sao chép", "copy:", "c"), ("Dán", "paste:", "v"),
      ("Chọn tất cả", "selectAll:", "a"),
    ] {
      edit.submenu?.addItem(
        withTitle: label, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    app.mainMenu = menu
    withExtendedLifetime(delegate) { app.run() }
  }
}
