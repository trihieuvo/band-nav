import Foundation
import AVFoundation

/// Giữ app chạy khi tắt màn hình bằng âm thanh im lặng lặp vô hạn.
/// Tương thích với SpeechAnnouncer: cùng category `.playback` + `.mixWithOthers`.
final class BackgroundKeeper {
    private var player: AVAudioPlayer?

    var isRunning: Bool { player?.isPlaying == true }

    func start() {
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

    func stop() {
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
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
