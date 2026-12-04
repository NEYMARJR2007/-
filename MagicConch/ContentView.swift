import SwiftUI
import AVFoundation
import UIKit

struct MagicConchAnswer: Identifiable {
    let id = UUID()
    let text: String
    let spriteName: String
    let audioFileName: String
    let yCenterRef: CGFloat
}

struct Bubble: Identifiable {
    let id = UUID()
    let xOffset: CGFloat
    let size: CGFloat
    let duration: Double
    let delay: Double
}

struct OutlinedCartoonText: View {
    let text: String
    let fontSize: CGFloat

    private let fillColor = Color(red: 1.0, green: 0.86, blue: 0.14)
    private let strokeColor = Color(red: 0.24, green: 0.16, blue: 0.04)

    var body: some View {
        ZStack {
            ForEach([-2, 0, 2], id: \.self) { x in
                ForEach([-2, 0, 2], id: \.self) { y in
                    Text(text)
                        .font(.system(size: fontSize, weight: .black, design: .rounded))
                        .foregroundColor(strokeColor)
                        .offset(x: CGFloat(x), y: CGFloat(y))
                }
            }
            Text(text)
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(fillColor)
        }
        .multilineTextAlignment(.center)
    }
}

@MainActor
final class ConchAudioManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    private var bgPlayer: AVAudioPlayer?
    private var voicePlayer: AVAudioPlayer?
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var didStartIntro = false

    func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    func playIntroAndStartMusic() {
        guard !didStartIntro else { return }
        didStartIntro = true
        configureSession()

        startBackgroundMusic(volume: 0.35)

        if let introURL = findAudioURL(named: "spongebob_intro"),
           let player = try? AVAudioPlayer(contentsOf: introURL) {
            voicePlayer = player
            voicePlayer?.delegate = self
            voicePlayer?.volume = 1.0
            voicePlayer?.play()
        } else {
            bgPlayer?.volume = 0.65
        }
    }

    func startBackgroundMusic(volume: Float = 0.60) {
        if let player = bgPlayer {
            player.volume = volume
            if !player.isPlaying {
                player.play()
            }
            return
        }
        if let bgURL = findAudioURL(named: "bg_music"),
           let player = try? AVAudioPlayer(contentsOf: bgURL) {
            bgPlayer = player
            bgPlayer?.numberOfLoops = -1
            bgPlayer?.volume = volume
            bgPlayer?.play()
        }
    }

    func playConchAnswer(_ answer: MagicConchAnswer) {
        configureSession()
        startBackgroundMusic(volume: 0.45)

        if let url = findAudioURL(named: answer.audioFileName),
           let player = try? AVAudioPlayer(contentsOf: url) {
            voicePlayer?.stop()
            voicePlayer = player
            voicePlayer?.delegate = self
            voicePlayer?.volume = 1.0
            voicePlayer?.play()
        } else {
            speechSynthesizer.stopSpeaking(at: .immediate)
            let utterance = AVSpeechUtterance(string: answer.text)
            utterance.voice = AVSpeechSynthesisVoice(language: "he-IL")
            utterance.rate = 0.45
            speechSynthesizer.speak(utterance)
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.bgPlayer?.volume = 0.65
        }
    }

    private func findAudioURL(named name: String) -> URL? {
        for ext in ["m4a", "mp3", "wav"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext) {
                return url
            }
        }
        return nil
    }
}

struct ContentView: View {
    @StateObject private var audioManager = ConchAudioManager()
    @State private var dragOffset: CGSize = .zero
    @State private var currentAnswer: MagicConchAnswer?
    @State private var answerOpacity: Double = 0.0
    @State private var bubbles: [Bubble] = []
    @State private var animateBubbles: Bool = false

    private let refW: CGFloat = 1080.0
    private let refH: CGFloat = 2340.0

    private let answers: [MagicConchAnswer] = [
        MagicConchAnswer(text: "כן", spriteName: "ans_yes", audioFileName: "yes", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא....", spriteName: "ans_no_long", audioFileName: "no_long", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא!", spriteName: "ans_no_sharp", audioFileName: "no_sharp", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא.", spriteName: "ans_no", audioFileName: "no", yCenterRef: 1873.0),
        MagicConchAnswer(text: "אני לא חושבת", spriteName: "ans_i_dont_think_so", audioFileName: "i_dont_think_so", yCenterRef: 1905.0)
    ]

    private func loadBundleImage(_ name: String) -> UIImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return UIImage(named: name)
    }

    private func mappedPoint(rx: CGFloat, ry: CGFloat, scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> CGPoint {
        CGPoint(x: offsetX + rx * scale, y: offsetY + ry * scale)
    }

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / refW, geo.size.height / refH)
            let offsetX = (geo.size.width - refW * scale) / 2.0
            let offsetY = (geo.size.height - refH * scale) / 2.0

            let conchCenter = mappedPoint(rx: 545.0, ry: 1190.0, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let anchorPoint = mappedPoint(rx: 548.0, ry: 1047.0, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let restingRing = mappedPoint(rx: 564.0, ry: 976.0, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let ringPosition = CGPoint(
                x: restingRing.x + dragOffset.width,
                y: restingRing.y + dragOffset.height
            )

            ZStack {
                backgroundLayer(size: geo.size, scale: scale)
                conchLayer(center: conchCenter, scale: scale)
                stringAndRingLayer(anchor: anchorPoint, ringPos: ringPosition, scale: scale)
                bubblesLayer(anchor: anchorPoint, scale: scale)
                answerLayer(scale: scale, offsetX: offsetX, offsetY: offsetY)
            }
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            audioManager.playIntroAndStartMusic()
        }
    }

    @ViewBuilder
    private func backgroundLayer(size: CGSize, scale: CGFloat) -> some View {
        if let bgImg = loadBundleImage("bg_clean") {
            Image(uiImage: bgImg)
                .resizable()
                .frame(width: refW * scale, height: refH * scale)
                .position(x: size.width / 2.0, y: size.height / 2.0)
        } else {
            Color(red: 0.10, green: 0.45, blue: 0.75)
        }
    }

    @ViewBuilder
    private func conchLayer(center: CGPoint, scale: CGFloat) -> some View {
        if let conchImg = loadBundleImage("conch_shell") {
            Image(uiImage: conchImg)
                .resizable()
                .frame(width: 750.0 * scale, height: 1120.0 * scale)
                .position(center)
        }
    }

    @ViewBuilder
    private func stringAndRingLayer(anchor: CGPoint, ringPos: CGPoint, scale: CGFloat) -> some View {
        Path { path in
            path.move(to: anchor)
            path.addLine(to: ringPos)
        }
        .stroke(
            Color(red: 0.93, green: 0.72, blue: 0.77),
            style: StrokeStyle(lineWidth: 11.0 * scale, lineCap: .round)
        )

        Circle()
            .fill(Color(red: 0.22, green: 0.14, blue: 0.16))
            .frame(width: 14.0 * scale, height: 14.0 * scale)
            .position(anchor)

        ringImageView(scale: scale)
            .contentShape(Circle().inset(by: -32))
            .position(ringPos)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        let distance = hypot(value.translation.width, value.translation.height)
                        withAnimation(.interpolatingSpring(stiffness: 270, damping: 14)) {
                            dragOffset = .zero
                        }
                        if distance > 28 {
                            triggerConchResponse()
                        }
                    }
            )
    }

    @ViewBuilder
    private func ringImageView(scale: CGFloat) -> some View {
        if let ringImg = loadBundleImage("pull_ring") {
            Image(uiImage: ringImg)
                .resizable()
                .frame(width: 76.0 * scale, height: 76.0 * scale)
        } else {
            Circle()
                .strokeBorder(Color.black, lineWidth: 2)
                .background(Circle().stroke(Color.white, lineWidth: 5))
                .frame(width: 28, height: 28)
        }
    }

    @ViewBuilder
    private func bubblesLayer(anchor: CGPoint, scale: CGFloat) -> some View {
        ForEach(bubbles) { bubble in
            let startY = anchor.y - 20.0 * scale
            let endY: CGFloat = -50.0
            let posX = anchor.x + 25.0 * scale + bubble.xOffset
            Circle()
                .stroke(Color.white.opacity(0.80), lineWidth: 1.5)
                .background(Circle().fill(Color.white.opacity(0.24)))
                .frame(width: bubble.size, height: bubble.size)
                .position(x: posX, y: animateBubbles ? endY : startY)
                .opacity(animateBubbles ? 0.0 : 0.95)
                .animation(.easeOut(duration: bubble.duration).delay(bubble.delay), value: animateBubbles)
        }
    }

    @ViewBuilder
    private func answerLayer(scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> some View {
        if let ans = currentAnswer {
            let pos = mappedPoint(rx: 540.0, ry: ans.yCenterRef, scale: scale, offsetX: offsetX, offsetY: offsetY)
            answerContentView(ans: ans, scale: scale)
                .position(pos)
                .opacity(answerOpacity)
        }
    }

    @ViewBuilder
    private func answerContentView(ans: MagicConchAnswer, scale: CGFloat) -> some View {
        if let uiImg = loadBundleImage(ans.spriteName) {
            Image(uiImage: uiImg)
                .resizable()
                .frame(width: uiImg.size.width * scale, height: uiImg.size.height * scale)
        } else {
            OutlinedCartoonText(text: ans.text, fontSize: 38)
        }
    }

    private func triggerConchResponse() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        let chosen = answers.randomElement()!
        currentAnswer = chosen
        withAnimation(.easeIn(duration: 0.14)) {
            answerOpacity = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) {
            withAnimation(.easeOut(duration: 0.45)) {
                answerOpacity = 0.0
            }
        }

        animateBubbles = false
        bubbles = (0..<8).map { i in
            Bubble(
                xOffset: CGFloat.random(in: -30...60),
                size: CGFloat.random(in: 12...28),
                duration: Double.random(in: 1.4...2.2),
                delay: Double(i) * 0.07
            )
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            animateBubbles = true
        }

        audioManager.playConchAnswer(chosen)
    }
}
