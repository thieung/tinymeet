import AVFoundation
import ScreenCaptureKit

struct Problem: LocalizedError {
  var message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

final class Track {
  let url: URL
  var output: AVAudioFile?
  var firstTime: Double?
  var frames: Int64 = 0
  var peak: Float = 0
  init(_ url: URL) { self.url = url }
  func append(_ buffer: AVAudioPCMBuffer, time: Double) throws {
    let format = buffer.format
    guard time.isFinite else { throw Problem("Không có mốc thời gian hợp lệ.") }
    if output == nil {
      let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: format.sampleRate,
        AVNumberOfChannelsKey: format.channelCount, AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ]
      output = try AVAudioFile(
        forWriting: url, settings: settings, commonFormat: format.commonFormat,
        interleaved: format.isInterleaved)
      firstTime = time
    }
    guard let output, let firstTime, output.processingFormat == format else {
      throw Problem("Định dạng thiết bị âm thanh thay đổi. Hãy bắt đầu bản thu mới.")
    }
    // Preserve pauses when the OS delivers no buffers on an inactive channel.
    var missing = Int64(((time - firstTime) * format.sampleRate).rounded()) - frames
    if missing > Int64(format.sampleRate * 0.12) {
      guard missing < Int64(format.sampleRate * 3600),
        let zero = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8192)
      else { throw Problem("Gián đoạn âm thanh quá dài.") }
      while missing > 0 {
        zero.frameLength = AVAudioFrameCount(min(missing, 8192))
        for plane in UnsafeMutableAudioBufferListPointer(zero.mutableAudioBufferList) {
          if let data = plane.mData { memset(data, 0, Int(plane.mDataByteSize)) }
        }
        try output.write(from: zero)
        frames += Int64(zero.frameLength)
        missing -= Int64(zero.frameLength)
      }
    }
    if let samples = buffer.floatChannelData?[0] {
      peak = (0..<Int(buffer.frameLength)).reduce(Float(0)) { max($0, abs(samples[$1])) }
    } else if let samples = buffer.int16ChannelData?[0] {
      peak = (0..<Int(buffer.frameLength)).reduce(Float(0)) {
        max($0, abs(Float(samples[$1])) / 32768)
      }
    }
    try output.write(from: buffer)
    frames += Int64(buffer.frameLength)
  }
}

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
  let dir: URL
  let mic, system: Track
  let queue = DispatchQueue(label: "tinymeet.samples")
  var stream: SCStream?
  var closed = false
  var failure: ((String) -> Void)?
  var warning: String = ""
  init(_ dir: URL) {
    self.dir = dir
    mic = Track(dir.appendingPathComponent("mic.wav"))
    system = Track(dir.appendingPathComponent("system.wav"))
  }
  func start() async throws {
    guard await AVCaptureDevice.requestAccess(for: .audio) else {
      throw Problem(
        "Hãy cho TinyMeet quyền Microphone trong Cài đặt hệ thống → Quyền riêng tư & Bảo mật.")
    }
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    guard let display = content.displays.first else {
      throw Problem("Không thấy màn hình đang hoạt động.")
    }
    let config = SCStreamConfiguration()
    config.capturesAudio = true
    config.captureMicrophone = true
    config.excludesCurrentProcessAudio = true
    config.sampleRate = 16000
    config.channelCount = 1
    config.width = 2
    config.height = 2
    config.minimumFrameInterval = CMTime(seconds: 1, preferredTimescale: 600)
    let filter = SCContentFilter(display: display, excludingWindows: [])
    let stream = SCStream(filter: filter, configuration: config, delegate: self)
    try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
    try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: queue)
    self.stream = stream
    try await stream.startCapture()
  }
  func stream(_ stream: SCStream, didStopWithError error: Error) {
    queue.async { self.report(error.localizedDescription) }
  }
  func report(_ message: String) {
    guard !closed, warning.isEmpty else { return }
    warning = message
    failure?(message)
  }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard !closed, warning.isEmpty, type == .audio || type == .microphone, sampleBuffer.isValid,
      sampleBuffer.dataReadiness == .ready
    else { return }
    do { try consume(sampleBuffer, type == .audio ? system : mic) } catch {
      report(error.localizedDescription)
    }
  }
  func consume(_ buffer: CMSampleBuffer, _ track: Track) throws {
    guard buffer.numSamples > 0 else { return }
    guard let desc = buffer.formatDescription else { throw Problem("Thiếu thông tin âm thanh.") }
    let format = AVAudioFormat(cmAudioFormatDescription: desc)
    guard
      let pcm = AVAudioPCMBuffer(
        pcmFormat: format, frameCapacity: AVAudioFrameCount(buffer.numSamples))
    else { throw Problem("Không đọc được định dạng âm thanh.") }
    pcm.frameLength = pcm.frameCapacity
    guard
      CMSampleBufferCopyPCMDataIntoAudioBufferList(
        buffer, at: 0, frameCount: Int32(buffer.numSamples), into: pcm.mutableAudioBufferList)
        == noErr
    else { throw Problem("Không sao chép được mẫu âm thanh.") }
    try track.append(pcm, time: buffer.presentationTimeStamp.seconds)
  }
  func levels() -> (Float, Float) {
    queue.sync {
      defer {
        mic.peak = 0
        system.peak = 0
      }
      return (mic.peak, system.peak)
    }
  }
  func finish() async throws {
    do { try await stream?.stopCapture() } catch {
      queue.sync { if warning.isEmpty { warning = error.localizedDescription } }
    }
    stream = nil
    try queue.sync {
      closed = true
      system.output = nil
      mic.output = nil
      guard let start = [mic.firstTime, system.firstTime].compactMap({ $0 }).min() else {
        throw Problem("Không thu được dữ liệu. Kiểm tra quyền mic và âm thanh hệ thống.")
      }
      let meta: [String: Any] = [
        "mic": (mic.firstTime ?? start) - start, "system": (system.firstTime ?? start) - start,
        "warning": warning,
      ]
      try JSONSerialization.data(withJSONObject: meta).write(
        to: dir.appendingPathComponent("capture.json"), options: .atomic)
    }
  }
}
