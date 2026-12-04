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
    let xRef: CGFloat
    let startYRef: CGFloat
    let sizeRef: CGFloat
    let duration: Double
    let delay: Double
}

struct GlossyBubbleView: View {
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            Color.white.opacity(0.03),
                            Color.white.opacity(0.14),
                            Color.white.opacity(0.46)
                        ]),
                        center: .center,
                        startRadius: diameter * 0.05,
                        endRadius: diameter * 0.50
                    )
                )
            Circle()
                .stroke(Color.white.opacity(0.88), lineWidth: max(1.4, diameter * 0.038))
            Circle()
                .fill(Color.white.opacity(0.75))
                .frame(width: diameter * 0.22, height: diameter * 0.14)
                .rotationEffect(.degrees(-32))
                .offset(x: -diameter * 0.21, y: -diameter * 0.21)
        }
        .frame(width: diameter, height: diameter)
    }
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
    private let audioEngine = AVAudioEngine()
    private let bgPlayerNode = AVAudioPlayerNode()
    private var bgBuffer: AVAudioPCMBuffer?
    private var isBgLoopScheduled = false

    private var voicePlayer: AVAudioPlayer?
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var didStartIntro = false
    private var isPlayingIntro = false

    override init() {
        super.init()
        // הגדרת סשן שמע פעם אחת בלבד כדי שמוזיקת הרקע לעולם לא תיקטע
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        setupBackgroundLoopEngine()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeVal = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeVal) else {
            return
        }
        if type == .ended, isBgLoopScheduled {
            try? AVAudioSession.sharedInstance().setActive(true)
            ensureBackgroundMusicPlaying()
        }
    }

    private func setupBackgroundLoopEngine() {
        guard let bgURL = findAudioURL(named: "bg_music"),
              let audioFile = try? AVAudioFile(forReading: bgURL) else {
            return
        }

        let format = audioFile.processingFormat
        let totalFrames = AVAudioFrameCount(audioFile.length)
        // קיצוץ זעיר של ריפוד AAC בקצוות כדי שהלופ יהיה רציף לחלוטין ללא הפסקה
        let trimFrames: AVAudioFrameCount = min(1024, totalFrames / 12)
        let loopFrames = totalFrames > trimFrames * 2 ? (totalFrames - trimFrames * 2) : totalFrames

        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: loopFrames) else {
            return
        }

        audioFile.framePosition = AVAudioFramePosition(trimFrames)
        try? audioFile.read(into: buffer, frameCount: loopFrames)
        bgBuffer = buffer

        audioEngine.attach(bgPlayerNode)
        audioEngine.connect(bgPlayerNode, to: audioEngine.mainMixerNode, format: format)
        bgPlayerNode.volume = 0.72
    }

    @objc private func handleAppDidBecomeActive() {
        if isBgLoopScheduled {
            ensureBackgroundMusicPlaying()
        }
    }

    func playIntroThenMusic() {
        guard !didStartIntro else { return }
        didStartIntro = true

        if let introURL = findAudioURL(named: "spongebob_intro"),
           let player = try? AVAudioPlayer(contentsOf: introURL) {
            isPlayingIntro = true
            voicePlayer = player
            voicePlayer?.delegate = self
            voicePlayer?.volume = 1.0
            voicePlayer?.prepareToPlay()
            voicePlayer?.play()
        } else {
            ensureBackgroundMusicPlaying()
        }
    }

    func ensureBackgroundMusicPlaying() {
        guard let buffer = bgBuffer else { return }

        if !audioEngine.isRunning {
            try? audioEngine.start()
        }

        if !isBgLoopScheduled {
            isBgLoopScheduled = true
            bgPlayerNode.scheduleBuffer(buffer, at: nil, options: [.loops], completionHandler: nil)
        }

        if !bgPlayerNode.isPlaying {
            bgPlayerNode.play()
        }
    }

    func playConchAnswer(_ answer: MagicConchAnswer) {
        // אם המשתמש משך בחוט עוד לפני שבובספוג סיים לדבר, מפעילים מיד גם את מוזיקת הרקע
        if isPlayingIntro {
            isPlayingIntro = false
        }
        ensureBackgroundMusicPlaying()

        if let url = findAudioURL(named: answer.audioFileName),
           let player = try? AVAudioPlayer(contentsOf: url) {
            voicePlayer?.stop()
            voicePlayer = player
            voicePlayer?.delegate = self
            voicePlayer?.volume = 1.0
            voicePlayer?.prepareToPlay()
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
            if self.isPlayingIntro {
                self.isPlayingIntro = false
                self.ensureBackgroundMusicPlaying()
            }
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
    @State private var answerScale: CGFloat = 0.85
    @State private var answerToken: UUID = UUID()
    @State private var bubbles: [Bubble] = []
    @State private var animateBubbles: Bool = false

    private let refW: CGFloat = 1080.0
    private let refH: CGFloat = 2340.0

    private let answers: [MagicConchAnswer] = [
        MagicConchAnswer(text: "כן", spriteName: "ans_yes", audioFileName: "yes", yCenterRef: 1850.0),
        MagicConchAnswer(text: "לא....", spriteName: "ans_no_long", audioFileName: "no_long", yCenterRef: 1836.0),
        MagicConchAnswer(text: "לא!", spriteName: "ans_no_sharp", audioFileName: "no_sharp", yCenterRef: 1836.0),
        MagicConchAnswer(text: "לא.", spriteName: "ans_no", audioFileName: "no", yCenterRef: 1850.0),
        MagicConchAnswer(text: "אני לא חושבת", spriteName: "ans_i_dont_think_so", audioFileName: "i_dont_think_so", yCenterRef: 1838.0),
        MagicConchAnswer(text: "אולי יום אחד", spriteName: "ans_maybe_someday", audioFileName: "maybe_someday", yCenterRef: 1838.0)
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
                bubblesLayer(scale: scale, offsetX: offsetX, offsetY: offsetY)
                answerLayer(scale: scale, offsetX: offsetX, offsetY: offsetY)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            audioManager.playIntroThenMusic()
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
        // קו מתאר כהה דק לחוט המשיכה כמו באנימציה המקורית
        Path { path in
            path.move(to: anchor)
            path.addLine(to: ringPos)
        }
        .stroke(
            Color(red: 0.24, green: 0.14, blue: 0.16),
            style: StrokeStyle(lineWidth: 15.0 * scale, lineCap: .round)
        )

        // החוט הוורוד הפנימי
        Path { path in
            path.move(to: anchor)
            path.addLine(to: ringPos)
        }
        .stroke(
            Color(red: 0.94, green: 0.73, blue: 0.78),
            style: StrokeStyle(lineWidth: 10.0 * scale, lineCap: .round)
        )

        Circle()
            .fill(Color(red: 0.22, green: 0.14, blue: 0.16))
            .frame(width: 14.0 * scale, height: 14.0 * scale)
            .position(anchor)

        ringImageView(scale: scale)
            .contentShape(Circle().inset(by: -36))
            .position(ringPos)
            .gesture(
                DragGesture(minimumDistance: 5)
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        let distance = hypot(value.translation.width, value.translation.height)
                        withAnimation(.interpolatingSpring(mass: 0.65, stiffness: 310, damping: 12)) {
                            dragOffset = .zero
                        }
                        if distance > 24 {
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
    private func bubblesLayer(scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> some View {
        ForEach(bubbles) { bubble in
            let startPos = mappedPoint(rx: bubble.xRef, ry: bubble.startYRef, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let endY: CGFloat = -90.0
            let diam = bubble.sizeRef * scale
            GlossyBubbleView(diameter: diam)
                .position(x: startPos.x, y: animateBubbles ? endY : startPos.y)
                .opacity(animateBubbles ? 0.0 : 0.96)
                .animation(.easeOut(duration: bubble.duration).delay(bubble.delay), value: animateBubbles)
        }
    }

    @ViewBuilder
    private func answerLayer(scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> some View {
        if let ans = currentAnswer {
            let pos = mappedPoint(rx: 540.0, ry: ans.yCenterRef, scale: scale, offsetX: offsetX, offsetY: offsetY)
            answerContentView(ans: ans, scale: scale)
                .scaleEffect(answerScale)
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
            OutlinedCartoonText(text: ans.text, fontSize: 42)
        }
    }

    private func triggerConchResponse() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        animateBubbles = false
        bubbles = (0..<8).map { i in
            Bubble(
                xRef: CGFloat.random(in: 590...920),
                startYRef: CGFloat.random(in: 1020...1240),
                sizeRef: CGFloat.random(in: 44...104),
                duration: Double.random(in: 1.45...2.15),
                delay: Double(i) * 0.05
            )
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            animateBubbles = true
        }

        let chosen = answers.randomElement()!
        let token = UUID()
        answerToken = token
        answerOpacity = 0.0

        audioManager.playConchAnswer(chosen)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            guard self.answerToken == token else { return }
            self.currentAnswer = chosen
            self.answerScale = 0.82
            withAnimation(.easeOut(duration: 0.12)) {
                self.answerOpacity = 1.0
                self.answerScale = 1.0
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.90) {
            guard self.answerToken == token else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                self.answerOpacity = 0.0
            }
        }
    }
}
