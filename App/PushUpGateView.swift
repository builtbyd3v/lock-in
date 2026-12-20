import SwiftUI

/// The toll: the front camera counts the push-ups, then hands over to the flip.
struct PushUpGateView: View {
    let target: Int
    let onCancel: () -> Void
    let onComplete: (Int) -> Void
    @StateObject private var camera = PushUpCamera()
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            switch camera.permission {
            case .denied:
                Page(id: "denied", back: Palette.red, lines: ["CAMERA", "IS OFF"], motion: .hop,
                     note: "LOCK-IN counts your reps with the front camera, on this iPhone only. No video is saved.") {
                    Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                        .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                    Button("Cancel", action: onCancel)
                        .buttonStyle(PillStyle(fill: nil, text: Color(Palette.ink)))
                }
            case .unavailable:
                Page(id: "unavailable", back: Palette.red, lines: ["NO", "CAMERA"], motion: .hop,
                     note: "The front camera did not start, so reps can’t be counted.") {
                    Button("Cancel", action: onCancel)
                        .buttonStyle(PillStyle(fill: Color(Palette.ink), text: Color(Palette.bone)))
                }
            case .checking, .authorized:
                live
            }
        }
        .onAppear { camera.start(target: target) }
        .onDisappear { camera.stop() }
        .sensoryFeedback(.impact(weight: .heavy), trigger: camera.reps)
        .sensoryFeedback(.success, trigger: camera.isComplete)
        .task(id: camera.isComplete) {
            // A beat, so the last rep lands on screen. Cancelling in that beat wins.
            guard camera.isComplete, (try? await Task.sleep(for: .seconds(0.45))) != nil else { return }
            onComplete(camera.target)
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(coaching)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color(Palette.ink))
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
                    .background(Color(camera.feedback == .done ? Palette.lime : Palette.bone), in: .capsule)
                Spacer()
                Button("Cancel", action: onCancel)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(minWidth: 64, minHeight: 48)
                    .contentShape(.rect)
            }
            Spacer()
            Text("\(camera.reps)/\(camera.target)")
                .font(Font(BigLayout.font(190)))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel("\(camera.reps) of \(camera.target) push-ups")
            if camera.reps == 0 {
                Text("Prop phone up or place flat under your chest").font(.system(size: 17, weight: .medium))
            }
            JarBar(fraction: camera.progress, height: 14)
        }
        .foregroundStyle(Color(Palette.bone))
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                Color.black
                if camera.permission == .authorized {
                    CameraPreviewView(session: camera.session, rotation: camera.rotation)
                }
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0.75), .clear], startPoint: .top, endPoint: .bottom).frame(height: 220)
                    Spacer(minLength: 0)
                    LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom).frame(height: 420)
                }
            }
            .ignoresSafeArea()
        }
    }

    private var coaching: String {
        switch camera.feedback {
        case .findBody: "Set phone down, get in plank"
        case .getInPosition: "Straighten arms to start"
        case .goDown: "Go down"
        case .pushUp: "Push up!"
        case .done: "Done!"
        }
    }
}

/// A lime bar on a dark surface.
struct JarBar: View {
    let fraction: Double
    var height: CGFloat = 8

    var body: some View {
        Capsule()
            .fill(Color(Palette.bone).opacity(0.22))
            .overlay {
                GeometryReader { geo in
                    Capsule().fill(Color(Palette.lime)).frame(width: geo.size.width * fraction)
                }
            }
            .clipShape(.capsule)
            .frame(height: height)
            .animation(.smooth, value: fraction)
            .accessibilityHidden(true)
    }
}
