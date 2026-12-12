import Foundation
import UIKit
import SGSimpleSettings

public final class AyuGramBadgeGlassView: UIView {
    private let effectView: UIVisualEffectView

    public override init(frame: CGRect) {
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = false
            effect = glass
        } else {
            effect = UIBlurEffect(style: .systemUltraThinMaterial)
        }
        self.effectView = UIVisualEffectView(effect: effect)
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.effectView.isUserInteractionEnabled = false
        self.effectView.clipsToBounds = true
        if #available(iOS 13.0, *) {
            self.effectView.layer.cornerCurve = .continuous
        }
        self.addSubview(self.effectView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public var cornerRadius: CGFloat = 0.0 {
        didSet {
            self.effectView.layer.cornerRadius = self.cornerRadius
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        self.effectView.frame = self.bounds
        self.effectView.layer.cornerRadius = min(self.cornerRadius, self.bounds.height / 2.0)
    }
}

public final class AyuGramWindowBadgeView: UIImageView {
    private let glassView = AyuGramBadgeGlassView(frame: CGRect())
    private let contentView = UIImageView()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.glassView.isHidden = true
        self.addSubview(self.glassView)
        self.addSubview(self.contentView)
    }

    public override init(image: UIImage?) {
        super.init(frame: CGRect())
        self.isUserInteractionEnabled = false
        self.glassView.isHidden = true
        self.addSubview(self.glassView)
        self.addSubview(self.contentView)
        self.image = image
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var image: UIImage? {
        get {
            return self.contentView.image
        }
        set {
            self.contentView.image = newValue
            self.updateGlass()
            self.setNeedsLayout()
        }
    }

    private func updateGlass() {
        let personal = AyuGramPersonalization.shared.settings
        if personal.appBadgeEnabled, !personal.appBadgeStudio.isEmpty, let document = AyuBadgeStore.shared.document(id: personal.appBadgeStudio), let shape = AyuBadgeRenderer.glassShape(document) {
            self.glassView.isHidden = false
            self.glassView.cornerRadius = shape.cornerRadius
        } else {
            self.glassView.isHidden = true
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        self.glassView.frame = self.bounds
        self.contentView.frame = self.bounds
    }
}
