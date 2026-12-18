import Foundation

/// A tracked body point in normalized Vision space (0...1, origin bottom-left).
struct BodyPoint: Equatable, Sendable {
    let x: Double
    let y: Double
    let confidence: Double
}

struct PoseSample: Equatable, Sendable {
    var leftShoulder: BodyPoint?
    var rightShoulder: BodyPoint?
    var leftElbow: BodyPoint?
    var rightElbow: BodyPoint?
    var leftWrist: BodyPoint?
    var rightWrist: BodyPoint?
    var nose: BodyPoint?
    var timestamp: TimeInterval
}

enum PushUpFeedback: String, Equatable, Sendable { case findBody, getInPosition, goDown, pushUp, done }

/// Counts push-ups from pose frames. Elbow angle when the arms show, shoulder span when the wrists leave the frame.
/// Both signals run side by side, so losing one mid-rep never resets the rep state.
struct PushUpCounter: Equatable, Sendable {
    let target: Int
    private(set) var reps = 0
    private(set) var feedback: PushUpFeedback = .findBody

    var isComplete: Bool { reps >= target }
    var progress: Double { target > 0 ? min(1, Double(reps) / Double(target)) : 1 }

    private enum Zone { case up, down }

    private var smoothedElbow: Double?
    private var smoothedSpan: Double?
    private var spanBaseline: Double?
    private var calibration: [Double] = []
    private var state: Zone?
    private var atBottom = false
    private var candidate: Zone?
    private var candidateFrames = 0
    private var candidateSince: TimeInterval = 0
    private var lastRep: TimeInterval?

    private static let alpha = 0.45
    private static let baselineAlpha = 0.25
    private static let minRepInterval = 0.55
    private static let minHold = 0.08

    init(target: Int) { self.target = target }

    mutating func reset() { self = PushUpCounter(target: target) }

    /// Returns true only on the frame that completes a rep.
    mutating func process(_ sample: PoseSample) -> Bool {
        if isComplete {
            feedback = .done
            return false
        }
        smoothedElbow = Self.ema(smoothedElbow, Self.elbowAngle(sample))
        smoothedSpan = Self.ema(smoothedSpan, Self.shoulderSpan(sample))
        guard smoothedElbow != nil || smoothedSpan != nil else {
            feedback = .findBody
            candidate = nil
            return false
        }
        if feedback == .findBody { feedback = state == nil ? .getInPosition : state == .up ? .goDown : .pushUp }

        // While the arms prove we are up, learn what "up" looks like in shoulder span.
        if state == .up, let e = smoothedElbow, e >= 145, let s = smoothedSpan, Self.plausible(s) {
            spanBaseline = spanBaseline.map { $0 + Self.baselineAlpha * (s - $0) } ?? s
        }

        let zone: Zone?
        if let e = smoothedElbow {
            calibration = []
            zone = e >= 145 ? .up : e <= 105 ? .down : nil
        } else if let s = smoothedSpan {
            guard let baseline = spanBaseline else {
                if state == nil, !atBottom { calibrate(s) }
                return false
            }
            zone = s <= baseline * 1.12 ? .up : s >= baseline * 1.32 ? .down : nil
        } else {
            zone = nil
        }
        guard let zone else {
            candidate = nil
            return false
        }
        if zone == .down { atBottom = true }
        if zone == candidate {
            candidateFrames += 1
        } else {
            candidate = zone
            candidateFrames = 1
            candidateSince = sample.timestamp
        }
        guard candidateFrames >= 2 || sample.timestamp - candidateSince >= Self.minHold else { return false }

        switch zone {
        case .down:
            if state == .up {
                state = .down
                feedback = .pushUp
            }
        case .up:
            atBottom = false
            let wasDown = state == .down
            state = .up
            feedback = .goDown
            if wasDown, lastRep.map({ sample.timestamp - $0 >= Self.minRepInterval }) ?? true {
                reps += 1
                lastRep = sample.timestamp
                if isComplete { feedback = .done }
                return true
            }
        }
        return false
    }

    private static func ema(_ old: Double?, _ new: Double?) -> Double? {
        new.map { n in old.map { $0 + alpha * (n - $0) } ?? n }
    }

    private static func plausible(_ span: Double) -> Bool { span > 0.08 && span < 0.75 }

    /// The first three steady, plausible frames set the "up" shoulder span.
    private mutating func calibrate(_ s: Double) {
        guard Self.plausible(s) else {
            calibration = []
            return
        }
        calibration.append(s)
        guard calibration.count >= 3 else { return }
        let mean = calibration.reduce(0, +) / 3
        if calibration.max()! - calibration.min()! < mean * 0.1 {
            spanBaseline = mean
            state = .up
            feedback = .goDown
        } else {
            calibration.removeFirst()
        }
    }

    private static func ok(_ b: BodyPoint?, _ min: Double) -> BodyPoint? { b.flatMap { $0.confidence >= min ? $0 : nil } }

    /// Mean elbow angle over the arms that show shoulder, elbow and wrist.
    private static func elbowAngle(_ p: PoseSample) -> Double? {
        let arms = [(p.leftShoulder, p.leftElbow, p.leftWrist), (p.rightShoulder, p.rightElbow, p.rightWrist)]
            .compactMap { s, e, w -> Double? in
                guard let s = ok(s, 0.3), let e = ok(e, 0.3), let w = ok(w, 0.3) else { return nil }
                return angleDegrees(a: s, b: e, c: w)
            }
        return arms.isEmpty ? nil : arms.reduce(0, +) / Double(arms.count)
    }

    private static func shoulderSpan(_ p: PoseSample) -> Double? {
        guard let l = ok(p.leftShoulder, 0.35), let r = ok(p.rightShoulder, 0.35) else { return nil }
        if let nose = ok(p.nose, 0.3) {
            let margin = 0.05
            guard nose.x >= min(l.x, r.x) - margin, nose.x <= max(l.x, r.x) + margin else { return nil }
        }
        return hypot(l.x - r.x, l.y - r.y)
    }

    /// Interior angle at `b`, in degrees (0...180).
    static func angleDegrees(a: BodyPoint, b: BodyPoint, c: BodyPoint) -> Double {
        let (ux, uy, vx, vy) = (a.x - b.x, a.y - b.y, c.x - b.x, c.y - b.y)
        let len = hypot(ux, uy) * hypot(vx, vy)
        guard len > 0 else { return 180 }
        return acos(max(-1, min(1, (ux * vx + uy * vy) / len))) * 180 / .pi
    }
}
