import Foundation
import AVFoundation

/// Giữ app chạy khi tắt màn hình bằng âm thanh im lặng lặp vô hạn.
/// Tương thích với SpeechAnnouncer: cùng category `.playback` + `.mixWithOthers`.
final class BackgroundKeeper: NSObject {
    static let shared = BackgroundKeeper()

    private var player: AVAudioPlayer?
    private var wantsRunning = false
    private var interrupted = false

    var isRunning: Bool {
        wantsRunning && !interrupted && player?.isPlaying == true
    }

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleMediaServicesReset(_:)),
            name: AVAudioSession.mediaServicesWereResetNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func start() {
        wantsRunning = true
        startPlaybackIfNeeded()
    }

    func stop() {
        wantsRunning = false
        interrupted = false
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Gọi sau khi SpeechAnnouncer tạm ngắt audio session để trả lại âm lượng nhạc.
    func restartAfterSessionReset() {
        guard wantsRunning else { return }
        player?.stop()
        player = nil
        startPlaybackIfNeeded()
    }

    private func startPlaybackIfNeeded() {
        guard wantsRunning, !interrupted else { return }
        guard player?.isPlaying != true else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            if player == nil {
                let p = try AVAudioPlayer(data: Self.silentWAV())
                p.numberOfLoops = -1
                p.volume = 0.01
                p.prepareToPlay()
                player = p
            }
            player?.play()
        } catch {
            print("BackgroundKeeper: \(error)")
        }
    }

    // MARK: - Audio session notifications

    @objc private func handleInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        switch type {
        case .began:
            interrupted = true
            player?.pause()
        case .ended:
            interrupted = false
            let rawOptions = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: rawOptions)
            if wantsRunning, options.contains(.shouldResume) {
                player?.stop()
                player = nil
                startPlaybackIfNeeded()
            }
        @unknown default:
            break
        }
    }

    @objc private func handleMediaServicesReset(_ notification: Notification) {
        // Audio server bị reset: player/session cũ không còn hợp lệ, dựng lại nếu vẫn cần chạy.
        let shouldRestart = wantsRunning
        player?.stop()
        player = nil
        interrupted = false
        if shouldRestart {
            startPlaybackIfNeeded()
        }
    }

    /// WAV mono 8 kHz, 16-bit, 1 giây im lặng.
    private static func silentWAV() -> Data {
        let rate: UInt32 = 8000
        let samples = Int(rate)
        let dataSize = UInt32(samples * 2)
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        d.append("RIFF".data(using: .ascii)!); u32(36 + dataSize)
        d.append("WAVEfmt ".data(using: .ascii)!); u32(16); u16(1); u16(1)
        u32(rate); u32(rate * 2); u16(2); u16(16)
        d.append("data".data(using: .ascii)!); u32(dataSize)
        d.append(Data(count: Int(dataSize)))
        return d
    }
}
