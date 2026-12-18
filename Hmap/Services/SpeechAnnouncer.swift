import Foundation
import AVFoundation

/// Đọc hướng dẫn bằng giọng tiếng Việt. Bên gọi tự kiểm tra cài đặt `voiceEnabled`.
@MainActor
final class SpeechAnnouncer: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechAnnouncer()

    private let synthesizer = AVSpeechSynthesizer()
    private var activeUtteranceID: ObjectIdentifier?
    private var isDucking = false

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        activateSession()
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        activeUtteranceID = ObjectIdentifier(utterance)
        synthesizer.speak(utterance)
    }

    func stop() {
        activeUtteranceID = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        restoreSession()
    }

    // MARK: - Audio session

    /// Tương thích với BackgroundKeeper: `.playback` + `.mixWithOthers`, thêm `.duckOthers` khi đọc.
    private func activateSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers, .duckOthers])
            try session.setActive(true)
            isDucking = true
        } catch {
            print("SpeechAnnouncer: \(error)")
        }
    }

    /// Trả lại category giống BackgroundKeeper, không tắt session để không làm hỏng keeper.
    private func restoreSession() {
        guard isDucking else { return }
        isDucking = false
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("SpeechAnnouncer: \(error)")
        }
    }

    private func handleEnd(identifier: ObjectIdentifier) {
        guard activeUtteranceID == identifier else { return }
        activeUtteranceID = nil
        if !synthesizer.isSpeaking {
            restoreSession()
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            self?.handleEnd(identifier: identifier)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            self?.handleEnd(identifier: identifier)
        }
    }
}
