import Foundation
import Testing
@testable import LockInCore

struct PushUpCounterTests {
    func pt(_ x: Double, _ y: Double, _ c: Double = 0.9) -> BodyPoint { BodyPoint(x: x, y: y, confidence: c) }

    /// Both arms with the given elbow angle.
    func arms(_ angle: Double, at t: TimeInterval, confidence: Double = 0.9) -> PoseSample {
        let a = angle * .pi / 180
        let wrist = pt(0.5 - 0.2 * cos(a), 0.5 + 0.2 * sin(a), confidence)
        let shoulder = pt(0.3, 0.5, confidence), elbow = pt(0.5, 0.5, confidence)
        return PoseSample(leftShoulder: shoulder, rightShoulder: shoulder, leftElbow: elbow, rightElbow: elbow,
                          leftWrist: wrist, rightWrist: wrist, nose: nil, timestamp: t)
    }

    func shoulders(span: Double, at t: TimeInterval, nose: BodyPoint? = nil) -> PoseSample {
        PoseSample(leftShoulder: pt(0.5 - span / 2, 0.5), rightShoulder: pt(0.5 + span / 2, 0.5), nose: nose, timestamp: t)
    }

    /// Feeds frames 0.1 s apart and returns how many reps they counted.
    func run(_ counter: inout PushUpCounter, _ angles: [Double], from start: TimeInterval = 0, dt: Double = 0.1) -> Int {
        angles.enumerated().reduce(0) { n, f in n + (counter.process(arms(f.element, at: start + Double(f.offset) * dt)) ? 1 : 0) }
    }

    let rep = [170.0, 170, 170, 90, 90, 90, 90, 170, 170, 170, 170]

    @Test func fullRepCountsOnTheFrameItFinishes() {
        var c = PushUpCounter(target: 3)
        var flags: [Bool] = []
        for (i, a) in rep.enumerated() { flags.append(c.process(arms(a, at: Double(i) * 0.1))) }
        #expect(flags.filter { $0 }.count == 1)
        #expect(c.reps == 1)
        #expect(flags.firstIndex(of: true)! >= 8)
    }

    @Test func feedbackFollowsTheMovement() {
        var c = PushUpCounter(target: 3)
        #expect(c.feedback == .findBody)
        _ = c.process(arms(100, at: 0))
        #expect(c.feedback == .getInPosition)
        for i in 1..<5 { _ = c.process(arms(170, at: Double(i) * 0.1)) }
        #expect(c.feedback == .goDown)
        for i in 5..<10 { _ = c.process(arms(80, at: Double(i) * 0.1)) }
        #expect(c.feedback == .pushUp)
    }

    @Test func threeRepsComplete() {
        var c = PushUpCounter(target: 3)
        let frames = Array([rep, rep, rep].joined())
        #expect(run(&c, frames) == 3)
        #expect(c.isComplete && c.feedback == .done && c.progress == 1)
        let extra = c.process(arms(90, at: 99))
        #expect(!extra && c.reps == 3)
    }

    @Test func halfRepIsRejected() {
        var c = PushUpCounter(target: 3)
        #expect(run(&c, [170, 170, 170, 125, 125, 125, 170, 170, 170, 170]) == 0)
    }

    @Test func fastJitterIsRejected() {
        var c = PushUpCounter(target: 3)
        let jitter: [Double] = [170, 170, 170] + (0..<20).flatMap { _ in [60.0, 175.0] }
        #expect(run(&c, jitter, dt: 0.05) == 0)
    }

    @Test func tooQuickRepIsRejected() {
        var c = PushUpCounter(target: 3)
        #expect(run(&c, rep) == 1)
        // Real angles, but the whole second rep fits in under 0.55 s after the first.
        #expect(run(&c, [40, 40, 40, 170, 170, 170, 170, 170], from: 1.1, dt: 0.03) == 0)
        #expect(c.reps == 1)
    }

    @Test func startingDownDoesNotCount() {
        var c = PushUpCounter(target: 3)
        #expect(run(&c, [80, 80, 80, 170, 170, 170]) == 0)
    }

    @Test func oneVisibleArmIsEnough() {
        var c = PushUpCounter(target: 3)
        var frames = Array(rep.enumerated()).map { arms($0.element, at: Double($0.offset) * 0.1) }
        for i in frames.indices { frames[i].rightWrist = nil }
        #expect(frames.filter { c.process($0) }.count == 1)
    }

    @Test func lowConfidenceFramesKeepProgress() {
        var c = PushUpCounter(target: 5)
        #expect(run(&c, rep) == 1)
        let blank = c.process(PoseSample(timestamp: 5))
        #expect(!blank && c.feedback == .findBody)
        let weak = c.process(arms(90, at: 5.1, confidence: 0.1))
        #expect(!weak)
        #expect(c.reps == 1)
        #expect(run(&c, rep, from: 6) == 1)
        #expect(c.reps == 2)
    }

    @Test func floorFlatShoulderSpanCountsReps() {
        var c = PushUpCounter(target: 3)
        let spans = [0.2, 0.2, 0.2, 0.2, 0.3, 0.3, 0.3, 0.3, 0.2, 0.2, 0.2, 0.2]
        let n = spans.enumerated().filter { c.process(shoulders(span: $0.element, at: Double($0.offset) * 0.1)) }.count
        #expect(n == 1 && c.reps == 1)
    }

    @Test func spanHalfDipIsRejected() {
        var c = PushUpCounter(target: 3)
        let spans = [0.2, 0.2, 0.2, 0.2, 0.23, 0.23, 0.23, 0.2, 0.2, 0.2]
        #expect(spans.enumerated().filter { c.process(shoulders(span: $0.element, at: Double($0.offset) * 0.1)) }.isEmpty)
    }

    @Test func spanIgnoresNoseOutsideShoulders() {
        var c = PushUpCounter(target: 3)
        let spans = [0.2, 0.2, 0.2, 0.2, 0.3, 0.3, 0.3, 0.3, 0.2, 0.2, 0.2, 0.2]
        let stray = pt(0.95, 0.5)
        #expect(spans.enumerated().filter { c.process(shoulders(span: $0.element, at: Double($0.offset) * 0.1, nose: stray)) }.isEmpty)
        #expect(c.feedback == .findBody)
    }

    /// Both arms at `angle` with shoulders `span` apart.
    func armsAndShoulders(_ angle: Double, span: Double, at t: TimeInterval) -> PoseSample {
        let a = angle * .pi / 180, (xl, xr) = (0.5 - span / 2, 0.5 + span / 2)
        let (el, er) = (pt(xl + 0.2, 0.5), pt(xr - 0.2, 0.5))
        return PoseSample(leftShoulder: pt(xl, 0.5), rightShoulder: pt(xr, 0.5), leftElbow: el, rightElbow: er,
                          leftWrist: pt(el.x - 0.2 * cos(a), 0.5 + 0.2 * sin(a)),
                          rightWrist: pt(er.x + 0.2 * cos(a), 0.5 + 0.2 * sin(a)), timestamp: t)
    }

    @Test func countsRepWhenWristsLeaveFrameAtBottom() {
        var c = PushUpCounter(target: 3)
        var frames = (0..<4).map { armsAndShoulders(170, span: 0.3, at: Double($0) * 0.1) }
        frames += (4..<10).map { shoulders(span: 0.45, at: Double($0) * 0.1) }
        frames += (10..<15).map { armsAndShoulders(170, span: 0.3, at: Double($0) * 0.1) }
        #expect(frames.filter { c.process($0) }.count == 1)
        #expect(c.reps == 1)
    }

    @Test func doesNotCalibrateSpanBaselineWhileAlreadyDown() {
        var c = PushUpCounter(target: 3)
        var frames = (0..<4).map { armsAndShoulders(80, span: 0.45, at: Double($0) * 0.1) }
        frames += (4..<10).map { shoulders(span: 0.45, at: Double($0) * 0.1) }
        #expect(frames.filter { c.process($0) }.isEmpty)
        #expect(c.feedback == .getInPosition)
    }

    @Test func resetClearsEverything() {
        var c = PushUpCounter(target: 3)
        _ = run(&c, rep)
        c.reset()
        #expect(c.reps == 0 && c.feedback == .findBody && c.target == 3)
    }

    @Test func angleHelper() {
        #expect(abs(PushUpCounter.angleDegrees(a: pt(0, 1), b: pt(0, 0), c: pt(1, 0)) - 90) < 0.001)
        #expect(abs(PushUpCounter.angleDegrees(a: pt(-1, 0), b: pt(0, 0), c: pt(1, 0)) - 180) < 0.001)
    }
}
