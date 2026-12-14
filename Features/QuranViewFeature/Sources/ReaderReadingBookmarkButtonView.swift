#if QURAN_SYNC
//
//  ReaderReadingBookmarkButtonView.swift
//

import UIKit

/// The reading bookmark bar button's view. A bar item offers a long press only as its menu, so the item shows this
/// view instead: a tap acts on the likely reading, and a long press opens the list of every reading bookmark.
///
/// It draws only the ribbon, so a bar's Liquid Glass group wraps it like the icon-only items beside it.
@MainActor
final class ReaderReadingBookmarkButtonView: UIButton {
    // MARK: Lifecycle

    init(tap: @escaping @MainActor () -> Void) {
        super.init(frame: .zero)
        var configuration = UIButton.Configuration.plain()
        // Bar items' symbol size, which stays fixed as Dynamic Type grows, like theirs.
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 17, weight: .regular, scale: .large)
        self.configuration = configuration
        configurationUpdateHandler = { button in
            (button as? Self)?.updateRibbon()
        }
        addAction(UIAction { _ in tap() }, for: .primaryActionTriggered)
        addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(onLongPress(_:))))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Internal

    /// Called when a long press begins, which cancels the tap.
    var longPress: (@MainActor () -> Void)?

    override var intrinsicContentSize: CGSize {
        CGSize(width: Self.side, height: Self.side)
    }

    /// Shows `image` in `color`, dimmed while disabled or pressed.
    func setRibbon(_ image: UIImage?, color: UIColor) {
        ribbonImage = image
        ribbonColor = color
        setNeedsUpdateConfiguration()
    }

    // MARK: Private

    /// The bar's minimum hit target.
    private static let side: CGFloat = 44

    private var ribbonImage: UIImage?
    private var ribbonColor: UIColor = .label

    /// A bar draws a custom view's template images in one vibrant color, whatever its tint, so the ribbon keeps
    /// its reading's color as an original image. UIKit doesn't dim those, so this does.
    private func updateRibbon() {
        let color: UIColor = if !isEnabled {
            .tertiaryLabel
        } else if isHighlighted {
            ribbonColor.withAlphaComponent(0.5)
        } else {
            ribbonColor
        }
        configuration?.image = ribbonImage?.withTintColor(color, renderingMode: .alwaysOriginal)
    }

    @objc
    private func onLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, isEnabled else {
            return
        }
        longPress?()
    }
}
#endif
