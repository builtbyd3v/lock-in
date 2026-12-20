import AVFoundation
import SwiftUI
import Vision

enum CameraPermission { case checking, authorized, denied, unavailable }

/// Runs the front camera and counts push-ups from body poses. Frames are read and dropped, never saved.
@MainActor final class PushUpCamera: NSObject, ObservableObject {
    @Published private(set) var reps = 0
    @Published private(set) var target = 0
    @Published private(set) var feedback = PushUpFeedback.findBody
    @Published private(set) var permission = CameraPermission.checking

    var isComplete: Bool { target > 0 && reps >= target }
    var progress: Double { target > 0 ? min(1, Double(reps) / Double(target)) : 0 }

    nonisolated let session = AVCaptureSession()
    /// How far iOS must turn the front camera's picture to stand upright in portrait. Set before `permission` is `.authorized`.
    private(set) var rotation: CGFloat = 90
    private var active = false

    private nonisolated let queue = DispatchQueue(label: "pushup-camera", qos: .userInitiated)
    // Only touched on `queue`.
    private nonisolated(unsafe) var counter = PushUpCounter(target: 0)
    private nonisolated(unsafe) var configuredRotation: CGFloat?
    private nonisolated(unsafe) let request = VNDetectHumanBodyPoseRequest()

    func start(target: Int) {
        self.target = target
        reps = 0
        feedback = .findBody
        active = true
        UIApplication.shared.isIdleTimerDisabled = true
        Task {
            let allowed = switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: true
            case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
            default: false
            }
            // The person can cancel while iOS is asking.
            guard active else { return }
            guard allowed else { return permission = .denied }
            queue.async { self.run(target: target) }
        }
    }

    func stop() {
        active = false
        UIApplication.shared.isIdleTimerDisabled = false
        queue.async { self.session.stopRunning() }
    }

    // MARK: On the camera queue

    private nonisolated func run(target: Int) {
        counter = PushUpCounter(target: target)
        if configuredRotation == nil { configuredRotation = configure() }
        let angle = configuredRotation
        if angle != nil { session.startRunning() }
        DispatchQueue.main.async {
            self.rotation = angle ?? 90
            self.permission = angle == nil ? .unavailable : .authorized
        }
    }

    /// Returns the rotation that makes frames upright, or nil if there is no usable camera.
    private nonisolated func configure() -> CGFloat? {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .high
        let output = AVCaptureVideoDataOutput()
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input), session.canAddOutput(output)
        else { return nil }
        session.addInput(input)
        session.addOutput(output)
        output.setSampleBufferDelegate(self, queue: queue)

        var angle: CGFloat = 90
        // Sensors are not all mounted the same way. This angle ignores gravity, which means nothing for a phone flat on the floor.
        if #available(iOS 27, *) {
            angle = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
                .videoRotationAngleRelative(toDeviceOrientation: .portrait)
        }
        if let connection = output.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
        return angle
    }
}

extension PushUpCamera: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        // The connection already turned the frame upright and left it unmirrored, hence `.up`.
        guard (try? VNImageRequestHandler(cvPixelBuffer: frame, orientation: .up).perform([request])) != nil else { return }
        let joints = (try? request.results?.first?.recognizedPoints(.all)) ?? [:]
        // Vision squeezes both axes into 0...1. Undo that for y, or a tall frame bends every elbow angle.
        let stretch = Double(CVPixelBufferGetHeight(frame)) / Double(CVPixelBufferGetWidth(frame))
        func point(_ name: VNHumanBodyPoseObservation.JointName) -> BodyPoint? {
            joints[name].map { BodyPoint(x: $0.location.x, y: $0.location.y * stretch, confidence: Double($0.confidence)) }
        }

        let before = (counter.reps, counter.feedback)
        _ = counter.process(PoseSample(
            leftShoulder: point(.leftShoulder), rightShoulder: point(.rightShoulder),
            leftElbow: point(.leftElbow), rightElbow: point(.rightElbow),
            leftWrist: point(.leftWrist), rightWrist: point(.rightWrist),
            nose: point(.nose), timestamp: CACurrentMediaTime()
        ))
        let (reps, feedback) = (counter.reps, counter.feedback)
        guard before != (reps, feedback) else { return }
        DispatchQueue.main.async {
            guard self.active else { return }
            self.reps = reps
            self.feedback = feedback
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let rotation: CGFloat

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.videoGravity = .resizeAspectFill
        view.preview.session = session
        if let connection = view.preview.connection, connection.isVideoRotationAngleSupported(rotation) {
            connection.videoRotationAngle = rotation
        }
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
