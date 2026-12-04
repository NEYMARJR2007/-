import SwiftUI
import AVFoundation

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
    var fillColor: Color = Color(red: 1.0, green: 0.86, blue: 0.14)
    var strokeColor: Color = Color(red: 0.24, green: 0.16, blue: 0.04)

    var body: some View {
        ZStack {
            ForEach([-2, -1, 0, 1, 2], id: \.self) { x in
                ForEach([-2, -1, 0, 1, 2], id: \.self) { y in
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

        // הפעלת מוזיקת הרקע בווליום עדין ברקע כבר מהרגע הראשון, ובמקביל דיבוב בובספוג בפתיחה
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

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        // החזרת מוזיקת הרקע לווליום רגיל לאחר סיום הדיבור
        bgPlayer?.volume = 0.65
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

    // קואורדינטות ייחוס מתוך הרזולוציה המקורית 1080x2340
    private let refW: CGFloat = 1080.0
    private let refH: CGFloat = 2340.0

    private let answers: [MagicConchAnswer] = [
        MagicConchAnswer(text: "כן", spriteName: "ans_yes", audioFileName: "yes", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא....", spriteName: "ans_no_long", audioFileName: "no_long", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא!", spriteName: "ans_no_sharp", audioFileName: "no_sharp", yCenterRef: 1873.0),
        MagicConchAnswer(text: "לא.", spriteName: "ans_no", audioFileName: "no", yCenterRef: 1873.0),
        MagicConchAnswer(text: "אני לא חושבת", spriteName: "ans_i_dont_think_so", audioFileName: "i_dont_think_so", yCenterRef: 1905.0)
    ]

    var body: some View {
        GeometryReader { geo in
            // התאמה פרופורציונלית לכל דגם אייפון (Fill עם יחס גובה-רוחב מדויק)
            let scale = max(geo.size.width / refW, geo.size.height / refH)
            let offsetX = (geo.size.width - refW * scale) / 2.0
            let offsetY = (geo.size.height - refH * scale) / 2.0

            let mapPoint: (CGFloat, CGFloat) -> CGPoint = { rx, ry in
                CGPoint(x: offsetX + rx * scale, y: offsetY + ry * scale)
            }

            // מרכז הקונכייה (crop box: x=170..920, y=630..1750 -> center 545, 1190)
            let conchCenter = mapPoint(545.0, 1190.0)
            // חור העיגון על הקונכייה: (548, 1047)
            let anchorPoint = mapPoint(548.0, 1047.0)
            // מיקום הטבעת במצב מנוחה: (564, 976)
            let restingRing = mapPoint(564.0, 976.0)
            let ringPosition = CGPoint(
                x: restingRing.x + dragOffset.width,
                y: restingRing.y + dragOffset.height
            )

            ZStack {
                // 1. רקע מקורי נקי לחלוטין (ללא פרסומות) עם הכותרת "קונכיית הקסם"
                if UIImage(named: "bg_clean") != nil {
                    Image("bg_clean")
                        .resizable()
                        .frame(width: refW * scale, height: refH * scale)
                        .position(x: geo.size.width / 2.0, y: geo.size.height / 2.0)
                        .ignoresSafeArea()
                } else {
                    Color(red: 0.10, green: 0.45, blue: 0.75).ignoresSafeArea()
                }

                // 2. הקונכייה המקורית במרכז
                if UIImage(named: "conch_shell") != nil {
                    Image("conch_shell")
                        .resizable()
                        .frame(width: 750.0 * scale, height: 1120.0 * scale)
                        .position(conchCenter)
                }

                // 3. חוט המשיכה הוורוד מחור העיגון אל הטבעת
                Path { path in
                    path.move(to: anchorPoint)
                    path.addLine(to: ringPosition)
                }
                .stroke(
                    Color(red: 0.93, green: 0.72, blue: 0.77),
                    style: StrokeStyle(lineWidth: 11.0 * scale, lineCap: .round)
                )

                // נקודת החור הכהה על הקונכייה
                Circle()
                    .fill(Color(red: 0.22, green: 0.14, blue: 0.16))
                    .frame(width: 14.0 * scale, height: 14.0 * scale)
                    .position(anchorPoint)

                // 4. הטבעת הלבנה המקורית הניתנת לגרירה
                Group {
                    if UIImage(named: "pull_ring") != nil {
                        Image("pull_ring")
                            .resizable()
                            .frame(width: 76.0 * scale, height: 76.0 * scale)
                    } else {
                        Circle()
                            .strokeBorder(Color.black, lineWidth: 2)
                            .background(Circle().stroke(Color.white, lineWidth: 5))
                            .frame(width: 28, height: 28)
                    }
                }
                .contentShape(Circle().inset(by: -32))
                .position(ringPosition)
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

                // 5. בועות מים עולות
                ForEach(bubbles) { bubble in
                    Circle()
                        .stroke(Color.white.opacity(0.80), lineWidth: 1.5)
                        .background(Circle().fill(Color.white.opacity(0.24)))
                        .frame(width: bubble.size, height: bubble.size)
                        .position(
                            x: anchorPoint.x + 25.0 * scale + bubble.xOffset,
                            y: animateBubbles ? -50 : anchorPoint.y - 20.0 * scale
                        )
                        .opacity(animateBubbles ? 0.0 : 0.95)
                        .animation(
                            .easeOut(duration: bubble.duration).delay(bubble.delay),
                            value: animateBubbles
                        )
                }

                // 6. טקסט התשובה המקורי בתחתית המסך
                if let ans = currentAnswer {
                    Group {
                        if let uiImg = UIImage(named: ans.spriteName) {
                            Image(uiImage: uiImg)
                                .resizable()
                                .frame(
                                    width: uiImg.size.width * scale,
                                    height: uiImg.size.height * scale
                                )
                        } else {
                            OutlinedCartoonText(text: ans.text, fontSize: 38)
                        }
                    }
                    .position(mapPoint(540.0, ans.yCenterRef))
                    .opacity(answerOpacity)
                }
            }
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            audioManager.playIntroAndStartMusic()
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
