import AVFoundation

/// 벨소리 미리듣기 (앱 안에서만). 알람 실제 울림은 AlarmKit 이 맡는다.
enum AudioPreview {
    private static var player: AVAudioPlayer?

    static func play(_ file: String) {
        let name = (file as NSString).deletingPathExtension
        let ext = (file as NSString).pathExtension
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
        } catch { }
    }
}
