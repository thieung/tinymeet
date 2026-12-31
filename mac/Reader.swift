import AVFoundation
import Foundation

/// Each reading owns its process, private temporary files and playback queue.
/// A cancelled job cannot resume playback after another meeting opens.
@MainActor
final class Reader: NSObject, AVAudioPlayerDelegate {
  private var job: Process?
  private var audio: AVAudioPlayer?
  private var pending: [Data] = []
  private var error = false
  private var finish: ((Bool) -> Void)?
  var active: Bool { finish != nil }

  func stop() {
    finish = nil
    if let job, job.isRunning { job.terminate() }
    job = nil
    audio?.stop()
    audio = nil
    pending.removeAll()
  }

  func read(_ dir: URL, finish: @escaping (Bool) -> Void) throws {
    stop()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(
      at: folder, withIntermediateDirectories: false,
      attributes: [.posixPermissions: 0o700])
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = [
      "-f", resources.appendingPathComponent("offline.zsh").path, "speak",
      dir.appendingPathComponent("meeting.json").path, folder.path,
    ]
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch {
      try? FileManager.default.removeItem(at: folder)
      throw error
    }
    job = p
    error = false
    self.finish = finish
    Task {
      defer { try? FileManager.default.removeItem(at: folder) }
      var count = 0
      do {
        for try await line in pipe.fileHandleForReading.bytes.lines {
          guard job === p else { break }
          guard line == String(count) else { throw Problem("Sai thứ tự giọng đọc.") }
          let url = folder.appendingPathComponent("\(count).wav")
          pending.append(try Data(contentsOf: url))
          try? FileManager.default.removeItem(at: url)
          count += 1
          advance()
        }
      } catch {
        if p.isRunning { p.terminate() }
        if job === p { self.error = true }
      }
      await Task.detached { p.waitUntilExit() }.value
      guard job === p else { return }
      job = nil
      error = error || p.terminationStatus != 0 || count == 0
      advance()
    }
  }

  private func advance() {
    guard audio == nil, active else { return }
    while !pending.isEmpty {
      if let player = try? AVAudioPlayer(data: pending.removeFirst()) {
        player.volume = 0.8
        player.delegate = self
        if player.play() {
          audio = player
          return
        }
      }
      error = true
    }
    if job == nil {
      let callback = finish
      finish = nil
      callback?(!error)
    }
  }

  nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully ok: Bool) {
    Task { @MainActor in
      guard self.audio === player else { return }
      self.audio = nil
      if !ok { self.error = true }
      self.advance()
    }
  }
}
