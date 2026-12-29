import SwiftUI
import UIKit

struct QuranTextView: UIViewRepresentable {
    var ayah: AyahRecord
    var fontSize: CGFloat
    var revealedSDKWords: Int
    var hideAllSDKWords: Bool
    var highlightSDKWord: Int?
    var ink: UIColor
    var cover: UIColor

    func makeUIView(context: Context) -> QuranCoverTextView {
        let view = QuranCoverTextView()
        view.isEditable = false
        view.isSelectable = false
        view.backgroundColor = .clear
        view.textAlignment = .right
        view.semanticContentAttribute = .forceRightToLeft
        view.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8)
        view.isScrollEnabled = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ uiView: QuranCoverTextView, context: Context) {
        uiView.apply(
            ayah: ayah,
            fontSize: fontSize,
            revealedSDKWords: revealedSDKWords,
            hideAllSDKWords: hideAllSDKWords,
            highlightSDKWord: highlightSDKWord,
            ink: ink,
            cover: cover
        )
    }
}

final class QuranCoverTextView: UITextView {
    private var coverRanges: [NSRange] = []
    private var coverColor: UIColor = .secondarySystemFill

    func apply(
        ayah: AyahRecord,
        fontSize: CGFloat,
        revealedSDKWords: Int,
        hideAllSDKWords: Bool,
        highlightSDKWord: Int?,
        ink: UIColor,
        cover: UIColor
    ) {
        coverColor = cover
        let font = UIFont(name: "KFGQPC HAFS Uthmanic Script", size: fontSize)
            ?? UIFont(name: "Geeza Pro", size: fontSize)
            ?? UIFont.systemFont(ofSize: fontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = 10

        let attributed = NSMutableAttributedString(
            string: ayah.text,
            attributes: [
                .font: font,
                .foregroundColor: ink,
                .paragraphStyle: paragraph
            ]
        )

        var hidden: [NSRange] = []
        var accessibilityParts: [String] = []
        for token in ayah.tokens {
            let range = NSRange(location: token.utf16Start, length: token.utf16Length)
            guard range.location + range.length <= attributed.length else { continue }
            if let sdk = token.sdkWord {
                let visible = !hideAllSDKWords && sdk <= revealedSDKWords
                if !visible {
                    attributed.addAttribute(.foregroundColor, value: UIColor.clear, range: range)
                    hidden.append(range)
                } else {
                    accessibilityParts.append(token.text)
                    if sdk == highlightSDKWord {
                        attributed.addAttribute(.backgroundColor, value: UIColor.systemTeal.withAlphaComponent(0.18), range: range)
                    }
                }
            } else if token.kind == "marker" {
                if hideAllSDKWords || revealedSDKWords == 0 {
                    attributed.addAttribute(.foregroundColor, value: UIColor.clear, range: range)
                    hidden.append(range)
                } else {
                    accessibilityParts.append(token.text)
                }
            } else if token.kind == "word" && token.sdkWord == nil {
                // Leading basmala stays visible as context and is not treated as a hidden answer.
                accessibilityParts.append(token.text)
            }
        }

        attributedText = attributed
        coverRanges = hidden
        accessibilityLabel = accessibilityParts.isEmpty ? String(localized: "Covered continuation") : accessibilityParts.joined(separator: " ")
        setNeedsDisplay()
        invalidateIntrinsicContentSize()
    }

    override func draw(_ rect: CGRect) {
        super.draw(rect)
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.saveGState()
        coverColor.setFill()
        for range in coverRanges {
            for coverRect in rects(for: range) {
                let padded = coverRect.insetBy(dx: -2, dy: -1)
                UIBezierPath(roundedRect: padded, cornerRadius: 4).fill()
            }
        }
        context.restoreGState()
    }

    private func rects(for range: NSRange) -> [CGRect] {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length),
              let textRange = textRange(from: start, to: end) else { return [] }
        return selectionRects(for: textRange).map(\.rect).filter { $0.width > 1 && $0.height > 1 }
    }

    override var intrinsicContentSize: CGSize {
        let width = bounds.width > 0 ? bounds.width : UIScreen.main.bounds.width - 48
        let size = sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: UIView.noIntrinsicMetric, height: size.height)
    }
}

struct CoveredPlaceholder: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.waslCover)
            .frame(maxWidth: .infinity, minHeight: 56)
            .accessibilityLabel(Text("Covered continuation"))
            .accessibilityAddTraits(.isStaticText)
    }
}
