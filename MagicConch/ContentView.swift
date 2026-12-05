import SwiftUI
import AVFoundation
import UIKit

enum AssetStore {
    static let bgClean: UIImage? = load("bg_clean")
    static let conchShell: UIImage? = load("conch_shell")
    static let pullRing: UIImage? = load("pull_ring")
    static let ansYes: UIImage? = load("ans_yes")
    static let ansNoLong: UIImage? = load("ans_no_long")
    static let ansNoSharp: UIImage? = load("ans_no_sharp")
    static let ansNo: UIImage? = load("ans_no")
    static let ansIDontThinkSo: UIImage? = load("ans_i_dont_think_so")
    static let ansMaybeSomeday: UIImage? = load("ans_maybe_someday")

    static func sprite(named name: String) -> UIImage? {
        switch name {
        case "ans_yes": return ansYes
        case "ans_no_long": return ansNoLong
        case "ans_no_sharp": return ansNoSharp
        case "ans_no": return ansNo
        case "ans_i_dont_think_so": return ansIDontThinkSo
        case "ans_maybe_someday": return ansMaybeSomeday
        default: return load(name)
        }
    }

    private static func load(_ name: String) -> UIImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return UIImage(named: name)
    }
}

/// שכבת רקע UIKit קבועה ואטומה לחלוטין שמונעת כל הבהוב בזמן אנימציות SwiftUI
struct StaticBackgroundImageView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIImageView {
        let iv = UIImageView(image: AssetStore.bgClean)
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.isOpaque = true
        iv.backgroundColor = UIColor(red: 0.14, green: 0.52, blue: 0.80, alpha: 1.0)
        return iv
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        // לעולם לא מעדכנים מחדש את תמונת הרקע בזמן גרירה או אנימציה
    }
}

struct MagicConchAnswer: Identifiable {
    let id = UUID()
    let text: String
    let spriteName: String
    let audioFileName: String
    let yCenterRef: CGFloat
}

struct BubbleSlot: Identifiable {
    let id: Int
    var xRef: CGFloat
    var startYRef: CGFloat
    var sizeRef: CGFloat
    var duration: Double
    var delay: Double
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

struct PullStringShape: Shape {
    let anchor: CGPoint
    let restingRing: CGPoint
    var dragOffset: CGSize
    let ringRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(dragOffset.width, dragOffset.height) }
        set { dragOffset = CGSize(width: newValue.first, height: newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let ringCenter = CGPoint(
            x: restingRing.x + dragOffset.width,
            y: restingRing.y + dragOffset.height
        )
        let dx = ringCenter.x - anchor.x
        let dy = ringCenter.y - anchor.y
        let dist = hypot(dx, dy)
        let endPoint: CGPoint
        if dist > ringRadius {
            let ratio = (dist - ringRadius) / dist
            endPoint = CGPoint(
                x: anchor.x + dx * ratio,
                y: anchor.y + dy * ratio
            )
        } else {
            endPoint = ringCenter
        }

        var path = Path()
        path.move(to: anchor)
        path.addLine(to: endPoint)
        return path
    }
}

struct SoundRippleArcsView: View {
    let scale: CGFloat
    @State private var pulse = false

    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { idx in
                Circle()
                    .trim(from: 0.72, to: 0.94)
                    .stroke(
                        Color.white.opacity(pulse ? 0.0 : 0.75),
                        style: StrokeStyle(lineWidth: 4.5 * scale, lineCap: .round)
                    )
                    .frame(
                        width: (54.0 + CGFloat(idx) * 28.0) * scale,
                        height: (54.0 + CGFloat(idx) * 28.0) * scale
                    )
                    .scaleEffect(pulse ? 1.28 : 0.88)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.55).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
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
    @State private var displayedAnswer: MagicConchAnswer = MagicConchAnswer(
        text: "כן",
        spriteName: "ans_yes",
        audioFileName: "yes",
        yCenterRef: 1850.0
    )
    @State private var answerOpacity: Double = 0.0
    @State private var answerScale: CGFloat = 0.88
    @State private var answerToken: UUID = UUID()
    @State private var rippleOpacity: Double = 0.0
    @State private var bubbles: [BubbleSlot] = (0..<8).map { i in
        BubbleSlot(
            id: i,
            xRef: 650 + CGFloat(i) * 32,
            startYRef: 1120,
            sizeRef: 64,
            duration: 1.7,
            delay: Double(i) * 0.05
        )
    }
    @State private var bubblesProgress: CGFloat = 0.0
    @State private var bubblesOpacity: Double = 0.0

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
            let restingRing = mappedPoint(rx: 572.0, ry: 972.0, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let ringDiameter = 104.0 * scale
            let ringEdgeRadius = 43.0 * scale
            let ringPosition = CGPoint(
                x: restingRing.x + dragOffset.width,
                y: restingRing.y + dragOffset.height
            )

            ZStack {
                // החוט מצויר מאחורי הקונכייה ומסתיים בדיוק בשפה החיצונית של הטבעת
                stringLayer(
                    anchor: anchorPoint,
                    restingRing: restingRing,
                    ringEdgeRadius: ringEdgeRadius,
                    scale: scale
                )

                conchLayer(center: conchCenter, scale: scale)

                SoundRippleArcsView(scale: scale)
                    .position(
                        x: anchorPoint.x + 12.0 * scale,
                        y: anchorPoint.y - 16.0 * scale
                    )
                    .opacity(rippleOpacity)
                    .allowsHitTesting(false)

                ringLayer(ringPos: ringPosition, diameter: ringDiameter)

                bubblesLayer(scale: scale, offsetX: offsetX, offsetY: offsetY)
                    .allowsHitTesting(false)

                answerLayer(scale: scale, offsetX: offsetX, offsetY: offsetY)
                    .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(
                StaticBackgroundImageView()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .ignoresSafeArea()
            )
        }
        .ignoresSafeArea()
        .onAppear {
            audioManager.playIntroThenMusic()
        }
    }

    @ViewBuilder
    private func conchLayer(center: CGPoint, scale: CGFloat) -> some View {
        if let conchImg = AssetStore.conchShell {
            Image(uiImage: conchImg)
                .resizable()
                .frame(width: 750.0 * scale, height: 1120.0 * scale)
                .position(center)
        }
    }

    @ViewBuilder
    private func stringLayer(anchor: CGPoint, restingRing: CGPoint, ringEdgeRadius: CGFloat, scale: CGFloat) -> some View {
        let stringShape = PullStringShape(
            anchor: anchor,
            restingRing: restingRing,
            dragOffset: dragOffset,
            ringRadius: ringEdgeRadius
        )

        ZStack {
            stringShape
                .stroke(
                    Color(red: 0.24, green: 0.14, blue: 0.16),
                    style: StrokeStyle(lineWidth: 16.0 * scale, lineCap: .round)
                )

            stringShape
                .stroke(
                    Color(red: 0.94, green: 0.73, blue: 0.78),
                    style: StrokeStyle(lineWidth: 10.5 * scale, lineCap: .round)
                )
        }
    }

    @ViewBuilder
    private func ringLayer(ringPos: CGPoint, diameter: CGFloat) -> some View {
        ringImageView(diameter: diameter)
            .contentShape(Circle().inset(by: -36))
            .position(ringPos)
            .gesture(
                DragGesture(minimumDistance: 5)
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        let distance = hypot(value.translation.width, value.translation.height)
                        withAnimation(.interpolatingSpring(mass: 0.45, stiffness: 460, damping: 24)) {
                            dragOffset = .zero
                        }
                        if distance > 24 {
                            triggerConchResponse()
                        }
                    }
            )
    }

    @ViewBuilder
    private func ringImageView(diameter: CGFloat) -> some View {
        if let ringImg = AssetStore.pullRing {
            Image(uiImage: ringImg)
                .resizable()
                .frame(width: diameter, height: diameter)
        } else {
            Circle()
                .strokeBorder(Color.black, lineWidth: 2)
                .background(Circle().stroke(Color.white, lineWidth: 6))
                .frame(width: diameter, height: diameter)
        }
    }

    @ViewBuilder
    private func bubblesLayer(scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> some View {
        ForEach(bubbles) { bubble in
            let startPos = mappedPoint(rx: bubble.xRef, ry: bubble.startYRef, scale: scale, offsetX: offsetX, offsetY: offsetY)
            let endY: CGFloat = -90.0
            let currentY = startPos.y + (endY - startPos.y) * bubblesProgress
            let diam = bubble.sizeRef * scale
            GlossyBubbleView(diameter: diam)
                .position(x: startPos.x, y: currentY)
                .opacity(bubblesOpacity)
        }
    }

    @ViewBuilder
    private func answerLayer(scale: CGFloat, offsetX: CGFloat, offsetY: CGFloat) -> some View {
        let pos = mappedPoint(rx: 540.0, ry: displayedAnswer.yCenterRef, scale: scale, offsetX: offsetX, offsetY: offsetY)
        answerContentView(ans: displayedAnswer, scale: scale)
            .scaleEffect(answerScale)
            .position(pos)
            .opacity(answerOpacity)
    }

    @ViewBuilder
    private func answerContentView(ans: MagicConchAnswer, scale: CGFloat) -> some View {
        if let uiImg = AssetStore.sprite(named: ans.spriteName) {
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

        // איפוס מיידי של הבועות ללא אנימציה ואז הרצה חלקה כלפי מעלה
        bubblesProgress = 0.0
        bubblesOpacity = 0.95
        for i in 0..<bubbles.count {
            bubbles[i].xRef = CGFloat.random(in: 590...920)
            bubbles[i].startYRef = CGFloat.random(in: 1020...1240)
            bubbles[i].sizeRef = CGFloat.random(in: 44...104)
        }
        withAnimation(.easeOut(duration: 1.75)) {
            bubblesProgress = 1.0
            bubblesOpacity = 0.0
        }

        let chosen = answers.randomElement()!
        let token = UUID()
        answerToken = token
        answerOpacity = 0.0
        rippleOpacity = 1.0

        audioManager.playConchAnswer(chosen)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            guard self.answerToken == token else { return }
            self.displayedAnswer = chosen
            self.answerScale = 0.88
            withAnimation(.easeOut(duration: 0.12)) {
                self.answerOpacity = 1.0
                self.answerScale = 1.0
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            guard self.answerToken == token else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                self.answerOpacity = 0.0
                self.rippleOpacity = 0.0
            }
        }
    }
}
