import AVFoundation

@Observable
final class AudioPlayer: NSObject, AVAudioPlayerDelegate {
    var isPlaying = false
    private var player: AVAudioPlayer?
    private var completion: (() -> Void)?

    func play(_ data: Data, onComplete: (() -> Void)? = nil) throws {
        let player = try AVAudioPlayer(data: data)
        player.delegate = self
        self.player = player
        self.completion = onComplete
        isPlaying = true
        player.play()
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        let pending = completion
        completion = nil
        pending?()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlaying = false
            self.player = nil
            self.completion?()
            self.completion = nil
        }
    }
}
