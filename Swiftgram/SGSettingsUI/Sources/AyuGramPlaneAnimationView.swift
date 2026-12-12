import Foundation
import UIKit

private let ayuPlaneRays: [(points: String, delay: Double)] = [
    (points: "512.0,512.0 913.2,-933.3 1192.4,-824.8", delay: 0.00),
    (points: "512.0,512.0 1715.1,-383.8 1881.6,-99.6", delay: -1.68),
    (points: "512.0,512.0 2004.5,661.8 1945.0,955.3", delay: -3.36),
    (points: "512.0,512.0 1659.3,1478.3 1420.7,1705.4", delay: -0.84),
    (points: "512.0,512.0 1165.5,1862.2 970.7,1940.1", delay: -2.52),
    (points: "512.0,512.0 -168.4,-824.8 110.8,-933.3", delay: -0.42),
    (points: "512.0,512.0 -857.6,-99.6 -691.1,-383.8", delay: -2.10),
    (points: "512.0,512.0 -921.0,955.3 -980.5,661.8", delay: -3.78),
    (points: "512.0,512.0 -396.7,1705.4 -635.3,1478.3", delay: -1.26),
    (points: "512.0,512.0 53.3,1940.1 -141.5,1862.2", delay: -2.94)
]

private let ayuPlaneLeftWing = "371.7,360.1 386.3,337.4 399.3,318.5 410.8,303.4 420.8,292.1 429.3,284.6 436.2,280.8 441.6,280.8 445.5,284.5 447.8,292.1 448.6,303.4 447.9,318.5 445.7,337.3 441.9,360.0 436.6,386.4 376.3,667.1 375.3,671.0 374.1,674.6 372.7,677.9 371.0,680.9 369.1,683.6 366.9,686.1 364.6,688.2 362.0,690.1 359.1,691.6 356.1,692.9 352.8,693.9 349.3,694.6 345.5,695.1 341.5,695.2 226.2,695.2 217.5,694.9 209.8,694.1 203.2,692.7 197.5,690.8 192.9,688.3 189.2,685.2 186.6,681.6 184.9,677.5 184.3,672.7 184.6,667.5 186.0,661.6 188.3,655.3 191.7,648.3 196.0,640.8"
private let ayuPlaneLeftBody = "470.1,429.5 470.3,428.6 470.6,427.7 470.8,426.9 471.2,426.1 471.6,425.3 472.0,424.5 472.4,423.8 472.9,423.1 473.5,422.5 474.1,421.8 474.7,421.2 475.4,420.6 476.1,420.1 476.8,419.5 482.3,415.9 483.5,415.1 484.6,414.5 485.7,414.1 486.6,413.9 487.5,413.8 488.3,413.9 488.9,414.1 489.5,414.5 490.0,415.1 490.4,415.9 490.7,416.8 491.0,417.9 491.1,419.2 491.2,420.6 491.2,767.1 491.0,772.7 490.6,777.6 489.9,781.8 488.9,785.2 487.6,787.8 486.1,789.7 484.2,790.8 482.1,791.1 479.7,790.8 477.0,789.6 474.0,787.7 470.8,785.0 467.2,781.6 463.4,777.4 416.2,723.1 415.5,722.2 414.9,721.3 414.3,720.5 413.8,719.5 413.4,718.6 413.0,717.7 412.7,716.7 412.5,715.8 412.4,714.8 412.3,713.7 412.3,712.7 412.3,711.7 412.4,710.6 412.6,709.5"
private let ayuPlaneRightBody = "611.4,709.5 611.6,710.6 611.7,711.7 611.7,712.7 611.7,713.7 611.6,714.8 611.5,715.8 611.3,716.7 611.0,717.7 610.6,718.6 610.2,719.5 609.7,720.5 609.1,721.3 608.5,722.2 607.8,723.1 560.6,777.4 556.8,781.6 553.2,785.0 550.0,787.7 547.0,789.6 544.3,790.8 541.9,791.1 539.8,790.8 537.9,789.7 536.4,787.8 535.1,785.2 534.1,781.8 533.4,777.6 533.0,772.7 532.8,767.1 532.8,420.6 532.9,419.2 533.0,417.9 533.3,416.8 533.6,415.9 534.0,415.1 534.5,414.5 535.1,414.1 535.7,413.9 536.5,413.8 537.4,413.9 538.3,414.1 539.4,414.5 540.5,415.1 541.7,415.9 547.2,419.5 547.9,420.1 548.6,420.6 549.3,421.2 549.9,421.8 550.5,422.5 551.1,423.1 551.6,423.8 552.0,424.5 552.4,425.3 552.8,426.1 553.2,426.9 553.4,427.7 553.7,428.6 553.9,429.5"
private let ayuPlaneRightWing = "828.0,640.8 832.3,648.3 835.7,655.3 838.0,661.6 839.4,667.5 839.7,672.7 839.1,677.5 837.4,681.6 834.8,685.2 831.1,688.3 826.5,690.8 820.8,692.7 814.2,694.1 806.5,694.9 797.8,695.2 682.5,695.2 678.5,695.1 674.7,694.6 671.2,693.9 667.9,692.9 664.9,691.6 662.0,690.1 659.4,688.2 657.1,686.1 654.9,683.6 653.0,680.9 651.3,677.9 649.9,674.6 648.7,671.0 647.7,667.1 587.4,386.4 582.1,360.0 578.3,337.3 576.1,318.5 575.4,303.4 576.2,292.1 578.5,284.5 582.4,280.8 587.8,280.8 594.7,284.6 603.2,292.1 613.2,303.4 624.7,318.5 637.7,337.4 652.3,360.1"

private func ayuPlanePath(_ points: String) -> CGPath {
    let path = CGMutablePath()
    var first = true
    for pair in points.split(separator: " ") {
        let values = pair.split(separator: ",").compactMap { Double($0) }
        guard values.count == 2 else {
            continue
        }
        let point = CGPoint(x: values[0], y: values[1])
        if first {
            path.move(to: point)
            first = false
        } else {
            path.addLine(to: point)
        }
    }
    path.closeSubpath()
    return path
}

private func ayuPlaneColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> UIColor {
    return UIColor(red: CGFloat((hex >> 16) & 0xff) / 255.0, green: CGFloat((hex >> 8) & 0xff) / 255.0, blue: CGFloat(hex & 0xff) / 255.0, alpha: alpha)
}

final class AyuGramPlaneAnimationView: UIView {
    private let contentLayer = CALayer()
    private let frameLayer = CAGradientLayer()
    private let frameMask = CAShapeLayer()
    private let innerLayer = CALayer()
    private let artLayer = CALayer()
    private let raysContainer = CALayer()
    private let raysMask = CAGradientLayer()
    private let fanLayer = CALayer()
    private var rayLayers: [CAShapeLayer] = []
    private let planeLayer = CALayer()
    private let wingsLayer = CALayer()
    private let leftWing = CAShapeLayer()
    private let rightWing = CAShapeLayer()
    private let leftBody = CAShapeLayer()
    private let rightBody = CAShapeLayer()
    private var streakLayers: [CAGradientLayer] = []
    private var isAnimating = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.backgroundColor = .clear

        let full = CGRect(x: 0.0, y: 0.0, width: 1024.0, height: 1024.0)
        self.contentLayer.bounds = full
        self.layer.addSublayer(self.contentLayer)

        self.frameLayer.frame = full
        self.frameLayer.colors = [ayuPlaneColor(0x7d62f0).cgColor, ayuPlaneColor(0x5a3fd0).cgColor]
        self.frameLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        self.frameLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        self.frameMask.path = UIBezierPath(roundedRect: full, cornerRadius: 230.0).cgPath
        self.frameLayer.mask = self.frameMask
        self.contentLayer.addSublayer(self.frameLayer)

        self.innerLayer.frame = CGRect(x: 112.0, y: 112.0, width: 800.0, height: 800.0)
        self.innerLayer.cornerRadius = 176.0
        self.innerLayer.masksToBounds = true
        self.innerLayer.backgroundColor = ayuPlaneColor(0x2b2241).cgColor
        if #available(iOS 13.0, *) {
            self.innerLayer.cornerCurve = .continuous
        }
        self.contentLayer.addSublayer(self.innerLayer)

        self.artLayer.frame = CGRect(x: -112.0, y: -112.0, width: 1024.0, height: 1024.0)
        self.artLayer.transform = CATransform3DMakeScale(0.78125, 0.78125, 1.0)
        self.innerLayer.addSublayer(self.artLayer)

        self.raysContainer.frame = full
        self.raysMask.type = .radial
        self.raysMask.frame = full
        self.raysMask.colors = [UIColor(white: 1.0, alpha: 0.0).cgColor, UIColor(white: 1.0, alpha: 0.0).cgColor, UIColor.white.cgColor, UIColor.white.cgColor]
        self.raysMask.locations = [0.0, 0.39, 0.52, 1.0]
        self.raysMask.startPoint = CGPoint(x: 0.5, y: 0.5)
        self.raysMask.endPoint = CGPoint(x: 0.5 + 760.0 / 1024.0, y: 0.5 + 760.0 / 1024.0)
        self.raysContainer.mask = self.raysMask
        self.artLayer.addSublayer(self.raysContainer)

        self.fanLayer.frame = full
        self.raysContainer.addSublayer(self.fanLayer)
        for ray in ayuPlaneRays {
            let layer = CAShapeLayer()
            layer.frame = full
            layer.path = ayuPlanePath(ray.points)
            layer.fillColor = UIColor.white.cgColor
            layer.opacity = 0.05
            self.fanLayer.addSublayer(layer)
            self.rayLayers.append(layer)
        }

        self.planeLayer.bounds = full
        self.planeLayer.anchorPoint = CGPoint(x: 0.5, y: 520.0 / 1024.0)
        self.planeLayer.position = CGPoint(x: 512.0, y: 520.0)
        self.artLayer.addSublayer(self.planeLayer)

        for x in [468.0, 508.0, 548.0] as [CGFloat] {
            let streak = CAGradientLayer()
            streak.frame = CGRect(x: x, y: 820.0, width: 8.0, height: 120.0)
            streak.cornerRadius = 4.0
            streak.colors = [UIColor(white: 1.0, alpha: 0.55).cgColor, UIColor(white: 1.0, alpha: 0.0).cgColor]
            streak.startPoint = CGPoint(x: 0.5, y: 0.0)
            streak.endPoint = CGPoint(x: 0.5, y: 1.0)
            streak.opacity = 0.0
            self.planeLayer.addSublayer(streak)
            self.streakLayers.append(streak)
        }

        self.wingsLayer.frame = full
        self.wingsLayer.shadowColor = UIColor.black.cgColor
        self.wingsLayer.shadowOpacity = 0.45
        self.wingsLayer.shadowOffset = CGSize(width: 0.0, height: 14.0)
        self.wingsLayer.shadowRadius = 16.0
        self.planeLayer.addSublayer(self.wingsLayer)

        let parts: [(CAShapeLayer, String, UInt32, CGPoint?)] = [
            (self.leftWing, ayuPlaneLeftWing, 0xf5f5f5, CGPoint(x: 330.0, y: 690.0)),
            (self.leftBody, ayuPlaneLeftBody, 0xf5f5f5, nil),
            (self.rightBody, ayuPlaneRightBody, 0xdcceff, nil),
            (self.rightWing, ayuPlaneRightWing, 0xc4aeff, CGPoint(x: 694.0, y: 690.0))
        ]
        for (layer, points, color, pivot) in parts {
            layer.bounds = full
            layer.path = ayuPlanePath(points)
            layer.fillColor = ayuPlaneColor(color).cgColor
            if let pivot {
                layer.anchorPoint = CGPoint(x: pivot.x / 1024.0, y: pivot.y / 1024.0)
                layer.position = pivot
            } else {
                layer.position = CGPoint(x: 512.0, y: 512.0)
            }
            self.wingsLayer.addSublayer(layer)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let side = min(self.bounds.width, self.bounds.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.contentLayer.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
        self.contentLayer.transform = CATransform3DMakeScale(side / 1024.0, side / 1024.0, 1.0)
        CATransaction.commit()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if self.window != nil {
            self.startAnimating()
        } else {
            self.stopAnimating()
        }
    }

    private func loop(_ animation: CAAnimation, offset: Double = 0.0) -> CAAnimation {
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        if offset != 0.0 {
            animation.timeOffset = offset
        }
        return animation
    }

    private func breathing(_ keyPath: String, from: Any, to: Any, half: Double) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = half
        animation.autoreverses = true
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        return animation
    }

    func startAnimating() {
        if self.isAnimating {
            return
        }
        self.isAnimating = true
        if UIAccessibility.isReduceMotionEnabled {
            for layer in self.rayLayers {
                layer.opacity = 0.1
            }
            return
        }
        let degree = Double.pi / 180.0

        self.fanLayer.add(self.loop(self.breathing("transform.rotation.z", from: -4.0 * degree, to: 4.0 * degree, half: 4.5)), forKey: "sway")

        for (index, layer) in self.rayLayers.enumerated() {
            let pulse = self.breathing("opacity", from: 0.035, to: 0.16, half: 2.1)
            let offset = (-ayuPlaneRays[index].delay).truncatingRemainder(dividingBy: 4.2)
            layer.add(self.loop(pulse, offset: offset), forKey: "pulse")
        }

        let fly = CAAnimationGroup()
        let lift = CABasicAnimation(keyPath: "transform.translation.y")
        lift.fromValue = 10.0
        lift.toValue = -16.0
        let tilt = CABasicAnimation(keyPath: "transform.rotation.z")
        tilt.fromValue = -1.5 * degree
        tilt.toValue = 1.5 * degree
        fly.animations = [lift, tilt]
        fly.duration = 1.6
        fly.autoreverses = true
        fly.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        self.planeLayer.add(self.loop(fly), forKey: "fly")

        let squeezed = NSValue(caTransform3D: CATransform3DMakeScale(0.96, 1.03, 1.0))
        let identity = NSValue(caTransform3D: CATransform3DIdentity)
        self.leftWing.add(self.loop(self.breathing("transform", from: identity, to: squeezed, half: 1.6)), forKey: "flap")
        self.rightWing.add(self.loop(self.breathing("transform", from: squeezed, to: identity, half: 1.6)), forKey: "flap")

        let streakOffsets: [Double] = [0.5, 0.0, 1.1]
        for (index, layer) in self.streakLayers.enumerated() {
            let fall = CABasicAnimation(keyPath: "transform.translation.y")
            fall.fromValue = -40.0
            fall.toValue = 150.0
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0.0, 0.9, 0.0]
            fade.keyTimes = [0.0, 0.2, 1.0]
            let group = CAAnimationGroup()
            group.animations = [fall, fade]
            group.duration = 1.6
            group.timingFunction = CAMediaTimingFunction(name: .linear)
            layer.add(self.loop(group, offset: streakOffsets[min(index, streakOffsets.count - 1)]), forKey: "fall")
        }
    }

    func stopAnimating() {
        if !self.isAnimating {
            return
        }
        self.isAnimating = false
        for layer in [self.fanLayer, self.planeLayer, self.leftWing, self.rightWing] as [CALayer] {
            layer.removeAllAnimations()
        }
        for layer in self.rayLayers {
            layer.removeAllAnimations()
        }
        for layer in self.streakLayers {
            layer.removeAllAnimations()
        }
    }
}
