import CoreGraphics
import QuartzCore
import UIKit

/// Draws water frames into a reusable bitmap.
final class WaterCanvas {
    let renderer: WaterRenderer
    private let context: CGContext

    init?(width: Int, height: Int) {
        guard let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 4 * width,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              context.data != nil else { return nil }
        self.context = context
        self.renderer = WaterRenderer(width: width, height: height)
    }

    func image(at t: Float) -> CGImage? {
        renderer.fill(context.data!.assumingMemoryBound(to: UInt8.self), t: t)
        return context.makeImage()
    }
}

/// The "flush data" moment: a whirlpool of Aegean water floods the screen
/// while the old content is dragged down the drain, then the water itself
/// drains away to reveal the cleared screen. All the shape and colour comes
/// from the pure functions in LGWaterMath.swift; this class only schedules
/// frames and owns the views.
@objc(LGFlushAnimator)
public final class FlushAnimator: NSObject {
    @objc public class var totalDuration: TimeInterval { Timeline.duration }

    /// Plays the flush over `container`. `snapshot` is a view of the old
    /// content (it is resized to the container and flushed). `completion`
    /// runs after the overlay has been removed.
    @objc(flushInView:snapshot:completion:)
    public class func flush(in container: UIView, snapshot: UIView?, completion: (() -> Void)?) {
        if UIAccessibility.isReduceMotionEnabled {
            FlushRun.quietFlush(in: container, snapshot: snapshot, completion: completion)
        } else {
            FlushRun(container: container, snapshot: snapshot, completion: completion).begin()
        }
    }
}

private final class FlushRun: NSObject {
    /// Water is rendered on a coarse grid and smoothly scaled up: cheap enough
    /// for every frame, and the interpolation reads as soft, liquid edges.
    private static let gridWidth = 96

    private let overlay: UIView
    private let water = CALayer()
    private let canvas: WaterCanvas?
    private let snapshot: UIView?
    private let completion: (() -> Void)?
    private var link: CADisplayLink?
    private var startTime: CFTimeInterval = 0

    init(container: UIView, snapshot: UIView?, completion: (() -> Void)?) {
        overlay = UIView(frame: container.bounds)
        overlay.accessibilityIdentifier = "sentenceBuilder.flushAnimation"
        overlay.isUserInteractionEnabled = true   // swallow taps while it plays
        overlay.clipsToBounds = true
        overlay.backgroundColor = .clear
        container.addSubview(overlay)

        let aspect = max(container.bounds.height, 1) / max(container.bounds.width, 1)
        canvas = WaterCanvas(width: Self.gridWidth, height: max(2, Int((CGFloat(Self.gridWidth) * aspect).rounded())))
        self.snapshot = snapshot
        self.completion = completion
        super.init()

        if let snapshot = snapshot {
            snapshot.frame = overlay.bounds
            overlay.addSubview(snapshot)
        }
        water.frame = overlay.bounds
        water.magnificationFilter = .linear
        water.contentsGravity = .resize
        overlay.layer.addSublayer(water)
    }

    func begin() {
        snapshot.map(Self.dragDown)
        startTime = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 40, preferred: 30)
        link.add(to: .main, forMode: .common)
        self.link = link
        draw(at: 0)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let t = Float((CACurrentMediaTime() - startTime) / Timeline.duration)
        guard t < 1 else { return finish() }
        draw(at: t)
    }

    private func draw(at t: Float) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        water.contents = canvas?.image(at: t)
        CATransaction.commit()
    }

    private func finish() {
        link?.invalidate()
        link = nil
        overlay.removeFromSuperview()
        completion?()
    }

    // MARK: Snapshot

    /// Samples a pure function of t into a keyframe animation, so the old
    /// screen follows exactly the curves defined in `Timeline`.
    private static func keyframes(_ keyPath: String, samples: Int = 96,
                                  _ f: @escaping (Float) -> Float) -> CAKeyframeAnimation {
        let ts = (0...samples).map { Float($0) / Float(samples) }
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = ts.map { NSNumber(value: f($0)) }
        animation.keyTimes = ts.map { NSNumber(value: $0) }
        animation.calculationMode = .linear
        animation.duration = Timeline.duration
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        return animation
    }

    private static func dragDown(_ view: UIView) {
        view.layer.add(keyframes("transform.rotation.z", Timeline.snapshotAngle), forKey: "angle")
        view.layer.add(keyframes("transform.scale", Timeline.snapshotScale), forKey: "scale")
        view.layer.add(keyframes("opacity", Timeline.snapshotAlpha), forKey: "alpha")
    }

    // MARK: Reduce Motion

    static func quietFlush(in container: UIView, snapshot: UIView?, completion: (() -> Void)?) {
        let overlay = UIView(frame: container.bounds)
        overlay.accessibilityIdentifier = "sentenceBuilder.flushAnimation"
        overlay.isUserInteractionEnabled = true
        container.addSubview(overlay)
        if let snapshot = snapshot {
            snapshot.frame = overlay.bounds
            overlay.addSubview(snapshot)
        }
        UIView.animate(withDuration: 0.4, animations: { overlay.alpha = 0 }) { _ in
            overlay.removeFromSuperview()
            completion?()
        }
    }
}
