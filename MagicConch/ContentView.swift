import SwiftUI
import AVFoundation

struct MagicConchAnswer: Identifiable {
    let id = UUID()
    let text: String
    let speechText: String
    let pitch: Float
    let rate: Float
    let audioFileName: String?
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
    var fillColor: Color = Color(red: 1.0, green: 0.85, blue: 0.14)
    var strokeColor: Color = Color(red: 0.24, green: 0.17, blue: 0.04)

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

struct FlowerCloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.25
        let petals = 5
        for i in 0..<petals {
            let angle = (Double(i) * (360.0 / Double(petals)) - 90.0) * .pi / 180.0
            let petalCenter = CGPoint(
                x: center.x + CGFloat(cos(angle)) * r * 0.95,
                y: center.y + CGFloat(sin(angle)) * r * 0.95
            )
            path.addEllipse(in: CGRect(
                x: petalCenter.x - r * 0.72,
                y: petalCenter.y - r * 0.72,
                width: r * 1.44,
                height: r * 1.44
            ))
        }
        path.addEllipse(in: CGRect(
            x: center.x - r * 0.65,
            y: center.y - r * 0.65,
            width: r * 1.3,
            height: r * 1.3
        ))
        return path
    }
}

struct ConchShellGraphic: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            let shellPinkLight = Color(red: 0.97, green: 0.83, blue: 0.86)
            let shellPinkMid = Color(red: 0.92, green: 0.71, blue: 0.76)
            let shellPinkDark = Color(red: 0.84, green: 0.59, blue: 0.66)
            let innerPurple = Color(red: 0.72, green: 0.46, blue: 0.58)
            let innerDeep = Color(red: 0.55, green: 0.32, blue: 0.44)
            let outlineColor = Color.black.opacity(0.82)

            // 1. גוף הקונכייה המרכזי והספירלה
            var mainBody = Path()
            mainBody.move(to: CGPoint(x: w * 0.18, y: h * 0.14))
            // קצה הספירלה העליון-שמאלי
            mainBody.addQuadCurve(
                to: CGPoint(x: w * 0.32, y: h * 0.18),
                control: CGPoint(x: w * 0.25, y: h * 0.12)
            )
            // מדרגת ספירלה 1
            mainBody.addQuadCurve(
                to: CGPoint(x: w * 0.43, y: h * 0.24),
                control: CGPoint(x: w * 0.39, y: h * 0.18)
            )
            // מדרגת ספירלה 2
            mainBody.addQuadCurve(
                to: CGPoint(x: w * 0.56, y: h * 0.32),
                control: CGPoint(x: w * 0.52, y: h * 0.25)
            )
            // כתף ימנית עליונה של הגוף
            mainBody.addCurve(
                to: CGPoint(x: w * 0.85, y: h * 0.56),
                control1: CGPoint(x: w * 0.70, y: h * 0.36),
                control2: CGPoint(x: w * 0.84, y: h * 0.44)
            )
            // שפה תחתונה של הפתח
            mainBody.addCurve(
                to: CGPoint(x: w * 0.74, y: h * 0.86),
                control1: CGPoint(x: w * 0.86, y: h * 0.70),
                control2: CGPoint(x: w * 0.81, y: h * 0.82)
            )
            // בטן תחתונה שמאלית
            mainBody.addCurve(
                to: CGPoint(x: w * 0.27, y: h * 0.54),
                control1: CGPoint(x: w * 0.56, y: h * 0.90),
                control2: CGPoint(x: w * 0.32, y: h * 0.76)
            )
            // צד שמאל עולה לספירלה
            mainBody.addCurve(
                to: CGPoint(x: w * 0.21, y: h * 0.34),
                control1: CGPoint(x: w * 0.22, y: h * 0.46),
                control2: CGPoint(x: w * 0.20, y: h * 0.39)
            )
            mainBody.addQuadCurve(
                to: CGPoint(x: w * 0.18, y: h * 0.23),
                control: CGPoint(x: w * 0.18, y: h * 0.29)
            )
            mainBody.addQuadCurve(
                to: CGPoint(x: w * 0.18, y: h * 0.14),
                control: CGPoint(x: w * 0.16, y: h * 0.18)
            )
            mainBody.closeSubpath()

            context.fill(
                mainBody,
                with: .linearGradient(
                    Gradient(colors: [shellPinkLight, shellPinkMid, shellPinkDark]),
                    startPoint: CGPoint(x: w * 0.2, y: h * 0.15),
                    endPoint: CGPoint(x: w * 0.8, y: h * 0.85)
                )
            )
            context.stroke(mainBody, with: .color(outlineColor), lineWidth: 2.2)

            // 2. פתח הקונכייה הסגול בצד ימין
            var lipOpening = Path()
            lipOpening.move(to: CGPoint(x: w * 0.72, y: h * 0.43))
            lipOpening.addCurve(
                to: CGPoint(x: w * 0.75, y: h * 0.85),
                control1: CGPoint(x: w * 0.86, y: h * 0.49),
                control2: CGPoint(x: w * 0.86, y: h * 0.76)
            )
            lipOpening.addCurve(
                to: CGPoint(x: w * 0.72, y: h * 0.43),
                control1: CGPoint(x: w * 0.65, y: h * 0.76),
                control2: CGPoint(x: w * 0.64, y: h * 0.53)
            )
            lipOpening.closeSubpath()

            context.fill(
                lipOpening,
                with: .linearGradient(
                    Gradient(colors: [innerPurple, innerDeep]),
                    startPoint: CGPoint(x: w * 0.68, y: h * 0.45),
                    endPoint: CGPoint(x: w * 0.82, y: h * 0.82)
                )
            )
            context.stroke(lipOpening, with: .color(outlineColor), lineWidth: 2.0)

            // 3. קווי הפרדה בין שלבי הספירלה
            let ridges: [(CGPoint, CGPoint, CGPoint)] = [
                (CGPoint(x: w * 0.18, y: h * 0.23), CGPoint(x: w * 0.32, y: h * 0.18), CGPoint(x: w * 0.26, y: h * 0.23)),
                (CGPoint(x: w * 0.21, y: h * 0.34), CGPoint(x: w * 0.43, y: h * 0.24), CGPoint(x: w * 0.33, y: h * 0.32)),
                (CGPoint(x: w * 0.26, y: h * 0.47), CGPoint(x: w * 0.56, y: h * 0.32), CGPoint(x: w * 0.42, y: h * 0.43))
            ]
            for (start, end, ctrl) in ridges {
                var ridge = Path()
                ridge.move(to: start)
                ridge.addQuadCurve(to: end, control: ctrl)
                context.stroke(ridge, with: .color(outlineColor.opacity(0.75)), lineWidth: 2.0)
            }

            // 4. קפלי עומק עדינים על גוף הקונכייה
            var crease = Path()
            crease.move(to: CGPoint(x: w * 0.48, y: h * 0.50))
            crease.addQuadCurve(
                to: CGPoint(x: w * 0.68, y: h * 0.78),
                control: CGPoint(x: w * 0.54, y: h * 0.68)
            )
            context.stroke(crease, with: .color(outlineColor.opacity(0.35)), lineWidth: 1.6)
        }
        .shadow(color: .white.opacity(0.55), radius: 14)
    }
}

struct ContentView: View {
    @State private var dragOffset: CGSize = .zero
    @State private var currentAnswer: String = ""
    @State private var showAnswer: Bool = false
    @State private var bubbles: [Bubble] = []
    @State private var animateBubbles: Bool = false
    @State private var audioPlayer: AVAudioPlayer?

    private let speechSynthesizer = AVSpeechSynthesizer()

    private let answers: [MagicConchAnswer] = [
        MagicConchAnswer(text: "כן", speechText: "כן.", pitch: 1.15, rate: 0.45, audioFileName: "yes"),
        MagicConchAnswer(text: "לא....", speechText: "לא...", pitch: 0.85, rate: 0.38, audioFileName: "no_long"),
        MagicConchAnswer(text: "לא!", speechText: "לא!", pitch: 1.25, rate: 0.52, audioFileName: "no_sharp"),
        MagicConchAnswer(text: "לא.", speechText: "לא.", pitch: 0.95, rate: 0.45, audioFileName: "no"),
        MagicConchAnswer(text: "אני לא חושבת", speechText: "אני לא חושבת.", pitch: 1.05, rate: 0.46, audioFileName: "i_dont_think_so")
    ]

    var body: some View {
        GeometryReader { geo in
            let conchCenter = CGPoint(x: geo.size.width * 0.50, y: geo.size.height * 0.49)
            // נקודת העיגון של החוט על כתף הקונכייה (יחסית למרכז)
            let anchorPoint = CGPoint(x: conchCenter.x + 14, y: conchCenter.y - 54)
            let restingRingOffset = CGSize(width: 14, height: -28)
            let currentRingOffset = CGSize(
                width: restingRingOffset.width + dragOffset.width,
                height: restingRingOffset.height + dragOffset.height
            )
            let ringPosition = CGPoint(
                x: anchorPoint.x + currentRingOffset.width,
                y: anchorPoint.y + currentRingOffset.height
            )

            ZStack {
                // 1. רקע תת-ימי כחול
                LinearGradient(
                    colors: [
                        Color(red: 0.14, green: 0.56, blue: 0.85),
                        Color(red: 0.05, green: 0.34, blue: 0.64)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                // ענני-פרחים ירקרקים ברקע (בסגנון ביקיני בוטום)
                Group {
                    FlowerCloudShape()
                        .fill(Color(red: 0.45, green: 0.85, blue: 0.55).opacity(0.14))
                        .frame(width: 170, height: 170)
                        .position(x: geo.size.width * 0.22, y: geo.size.height * 0.25)

                    FlowerCloudShape()
                        .fill(Color(red: 0.45, green: 0.85, blue: 0.55).opacity(0.13))
                        .frame(width: 210, height: 210)
                        .position(x: geo.size.width * 0.86, y: geo.size.height * 0.58)

                    FlowerCloudShape()
                        .fill(Color(red: 0.45, green: 0.85, blue: 0.55).opacity(0.11))
                        .frame(width: 140, height: 140)
                        .position(x: geo.size.width * 0.18, y: geo.size.height * 0.72)
                }

                // גבעות ירוקות בתחתית המסך
                VStack {
                    Spacer()
                    ZStack(alignment: .bottom) {
                        Ellipse()
                            .fill(Color(red: 0.24, green: 0.47, blue: 0.19))
                            .frame(width: geo.size.width * 1.35, height: 125)
                            .offset(x: -55, y: 48)
                        Ellipse()
                            .fill(Color(red: 0.33, green: 0.58, blue: 0.25))
                            .frame(width: geo.size.width * 1.35, height: 115)
                            .offset(x: 65, y: 52)
                    }
                }
                .ignoresSafeArea()

                // 2. כותרת עליונה
                VStack {
                    OutlinedCartoonText(text: "קונכיית הקסם", fontSize: 44)
                        .padding(.top, 34)
                    Spacer()
                }

                // 3. הקונכייה במרכז
                ConchShellGraphic()
                    .frame(width: 280, height: 330)
                    .position(conchCenter)

                // 4. חוט המשיכה וטבעת האחיזה
                Path { path in
                    path.move(to: anchorPoint)
                    path.addLine(to: ringPosition)
                }
                .stroke(
                    Color(red: 0.94, green: 0.72, blue: 0.77),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                )

                // חור העיגון על הקונכייה
                Circle()
                    .fill(Color.black.opacity(0.8))
                    .frame(width: 8, height: 8)
                    .position(anchorPoint)

                // הטבעת הלבנה הניתנת לגרירה
                ZStack {
                    Circle()
                        .stroke(Color.black.opacity(0.85), lineWidth: 8)
                        .frame(width: 22, height: 22)
                    Circle()
                        .stroke(Color.white, lineWidth: 5)
                        .frame(width: 22, height: 22)
                }
                .contentShape(Circle().inset(by: -30))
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
                            if distance > 30 {
                                triggerConchResponse()
                            }
                        }
                )

                // 5. בועות מים עולות
                ForEach(bubbles) { bubble in
                    Circle()
                        .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                        .background(Circle().fill(Color.white.opacity(0.24)))
                        .frame(width: bubble.size, height: bubble.size)
                        .position(
                            x: anchorPoint.x + 40 + bubble.xOffset,
                            y: animateBubbles ? -50 : anchorPoint.y - 30
                        )
                        .opacity(animateBubbles ? 0.0 : 0.95)
                        .animation(
                            .easeOut(duration: bubble.duration).delay(bubble.delay),
                            value: animateBubbles
                        )
                }

                // 6. טקסט התשובה בתחתית
                VStack {
                    Spacer()
                    if showAnswer {
                        OutlinedCartoonText(text: currentAnswer, fontSize: 38)
                            .padding(.bottom, 76)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func triggerConchResponse() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        let chosen = answers.randomElement()!
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            currentAnswer = chosen.text
            showAnswer = true
        }

        // הפעלת בועות
        animateBubbles = false
        bubbles = (0..<8).map { i in
            Bubble(
                xOffset: CGFloat.random(in: -25...65),
                size: CGFloat.random(in: 12...30),
                duration: Double.random(in: 1.4...2.2),
                delay: Double(i) * 0.07
            )
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            animateBubbles = true
        }

        // השמעת קול (MP3 מתוך תיקיית Sounds אם הוספת, אחרת הקראה מובנית בעברית)
        if let fileName = chosen.audioFileName,
           let url = Bundle.main.url(forResource: fileName, withExtension: "mp3"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            audioPlayer = player
            player.play()
        } else {
            speechSynthesizer.stopSpeaking(at: .immediate)
            let utterance = AVSpeechUtterance(string: chosen.speechText)
            utterance.voice = AVSpeechSynthesisVoice(language: "he-IL")
            utterance.pitchMultiplier = chosen.pitch
            utterance.rate = chosen.rate
            speechSynthesizer.speak(utterance)
        }
    }
}
