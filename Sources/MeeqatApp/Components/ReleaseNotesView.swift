import MeeqatCore
import SwiftUI

/// Styled GitHub Release Notes view that renders full Markdown cleanly in Meeqat's nocturnal gold palette.
struct ReleaseNotesView: View {
    let markdown: String

    private var blocks: [MarkdownBlock] {
        ReleaseNotesMarkdown.parse(markdown)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                blockView(block, isFirst: index == 0)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(MeeqatColors.obsidianDeep.opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(MeeqatColors.subtleBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock, isFirst: Bool) -> some View {
        switch block {
        case .heading(let level, let runs):
            let size: CGFloat = level <= 2 ? 16 : 13.5
            let baseColor = level <= 2 ? MeeqatColors.ivoryText : MeeqatColors.champagneGold
            Text(attributed(runs, baseSize: size, baseColor: baseColor, defaultBold: true))
                .lineSpacing(3)
                .padding(.top, isFirst ? 0 : 6)

        case .paragraph(let runs):
            Text(attributed(runs, baseSize: 13.5, baseColor: MeeqatColors.ivoryText.opacity(0.84), defaultBold: false))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

        case .bulletItem(let depth, let runs):
            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(depth == 0 ? MeeqatColors.champagneGold : MeeqatColors.champagneGold.opacity(0.65))
                    .frame(width: depth == 0 ? 5.5 : 4.5, height: depth == 0 ? 5.5 : 4.5)
                    .padding(.top, 6.5)
                Text(attributed(runs, baseSize: 13.5, baseColor: MeeqatColors.ivoryText.opacity(0.84), defaultBold: false))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, CGFloat(depth) * 16)

        case .numberedItem(let number, let depth, let runs):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number).")
                    .font(MeeqatFonts.tabularTime(12.5))
                    .foregroundStyle(MeeqatColors.champagneGold)
                    .frame(minWidth: 18, alignment: .trailing)
                Text(attributed(runs, baseSize: 13.5, baseColor: MeeqatColors.ivoryText.opacity(0.84), defaultBold: false))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, CGFloat(depth) * 16)

        case .blockquote(let runs):
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(MeeqatColors.champagneGold.opacity(0.75))
                    .frame(width: 2.5)
                Text(attributed(runs, baseSize: 13, baseColor: MeeqatColors.mutedIvory, defaultBold: false))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(MeeqatColors.obsidianElevated.opacity(0.45))
            )

        case .codeBlock(_, let code):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(MeeqatColors.champagneGold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(MeeqatColors.obsidianDeep)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(MeeqatColors.subtleBorder, lineWidth: 1)
            )

        case .divider:
            Rectangle()
                .fill(MeeqatColors.hairline)
                .frame(height: 1)
                .padding(.vertical, 2)
        }
    }

    private func attributed(
        _ runs: [MarkdownRun],
        baseSize: CGFloat,
        baseColor: Color,
        defaultBold: Bool
    ) -> AttributedString {
        var result = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            if run.code {
                part.font = .system(size: max(11.5, baseSize - 1), weight: .medium, design: .monospaced)
                part.foregroundColor = MeeqatColors.champagneGold
                part.backgroundColor = MeeqatColors.champagneGold.opacity(0.14)
            } else {
                let isBold = run.bold || defaultBold
                var font: Font = isBold
                    ? Font.custom("PlusJakartaSans-SemiBold", size: baseSize)
                    : Font.custom("PlusJakartaSans-Regular", size: baseSize)
                if run.italic {
                    font = font.italic()
                }
                part.font = font
                if let urlStr = run.linkURL, let url = URL(string: urlStr) {
                    part.link = url
                    part.foregroundColor = MeeqatColors.champagneGold
                    part.underlineStyle = .single
                } else {
                    part.foregroundColor = isBold ? MeeqatColors.ivoryText : baseColor
                }
            }
            if run.strikethrough {
                part.strikethroughStyle = .single
            }
            result.append(part)
        }
        return result
    }
}
