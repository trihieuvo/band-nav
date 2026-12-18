import Foundation
import AVFoundation

/// Đọc hướng dẫn bằng giọng tiếng Việt. Bên gọi tự kiểm tra cài đặt `voiceEnabled`.
@MainActor
final class SpeechAnnouncer: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechAnnouncer()

    private let synthesizer = AVSpeechSynthesizer()
    private var activeUtteranceID: ObjectIdentifier?
    private var activeCompletion: (@MainActor () -> Void)?
    private var isDucking = false

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        speak(text, completion: nil)
    }

    func speak(_ text: String, completion: (@MainActor () -> Void)?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion?()
            return
        }
        if synthesizer.isSpeaking {
            let previous = activeCompletion
            activeCompletion = nil
            activeUtteranceID = nil
            synthesizer.stopSpeaking(at: .immediate)
            previous?()
        } else if activeCompletion != nil {
            let previous = activeCompletion
            activeCompletion = nil
            activeUtteranceID = nil
            previous?()
        }
        activateSession()
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        activeUtteranceID = ObjectIdentifier(utterance)
        activeCompletion = completion
        synthesizer.speak(utterance)
    }

    func stop() {
        let completion = activeCompletion
        activeCompletion = nil
        activeUtteranceID = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        completion?()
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

    /// Trả lại category giống BackgroundKeeper; tắt session để hệ thống trả âm lượng nhạc sau khi duck.
    /// Nếu keeper đang chạy thì phát lại keeper sau khi deactivate.
    private func restoreSession() {
        guard isDucking else { return }
        isDucking = false
        let session = AVAudioSession.sharedInstance()
        let keeperWasRunning = BackgroundKeeper.shared.isRunning
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("SpeechAnnouncer: \(error)")
        }
        if keeperWasRunning {
            BackgroundKeeper.shared.restartAfterSessionReset()
        }
    }

    private func handleEnd(identifier: ObjectIdentifier) {
        guard activeUtteranceID == identifier else { return }
        activeUtteranceID = nil
        if !synthesizer.isSpeaking {
            let completion = activeCompletion
            activeCompletion = nil
            restoreSession()
            completion?()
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
