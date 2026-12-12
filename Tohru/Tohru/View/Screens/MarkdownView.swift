//
//  MarkdownView.swift
//  Tohru
//
//  Read view for a task body. Block structure comes from `MarkdownDocument`;
//  inline emphasis is parsed by Foundation's AttributedString so bold, italic,
//  code spans and links behave the way users expect.
//

import SwiftUI

struct MarkdownView: View {
    let markdown: String
    var onToggleCheckbox: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(MarkdownDocument.blocks(markdown)) { block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case let .heading(level, text, _):
            Text(inline(text))
                .font(headingFont(level))
                .padding(.top, level <= 2 ? 8 : 4)

        case let .paragraph(text, _):
            Text(inline(text))

        case let .bullet(_, checked, text, line):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let checked {
                    Button {
                        onToggleCheckbox?(line)
                    } label: {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .foregroundStyle(checked ? Color.accentColor : Color.secondary)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(checked ? "Mark incomplete" : "Mark complete")
                } else {
                    Text("•").foregroundStyle(.secondary)
                }
                Text(inline(text))
                    .strikethrough(checked == true)
                    .foregroundStyle(checked == true ? .secondary : .primary)
            }

        case let .ordered(number, text, _):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number).").foregroundStyle(.secondary).monospacedDigit()
                Text(inline(text))
            }

        case let .quote(text, _):
            HStack(alignment: .top, spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.secondary.opacity(0.35))
                    .frame(width: 3)
                Text(inline(text)).foregroundStyle(.secondary)
            }

        case let .code(text, _):
            Text(text)
                .font(.system(.callout, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

        case .divider(_):
            Divider()
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .title2.weight(.semibold)
        case 2: return .title3.weight(.semibold)
        case 3: return .headline
        default: return .subheadline.weight(.semibold)
        }
    }

    private func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

#Preview {
    ScrollView {
        MarkdownView(
            markdown: """
            # Heading

            A paragraph with **bold** text and a `code` span.

            - [ ] Open item
            - [x] Done item
            """
        )
        .padding()
    }
    .background(TohruBackground())
}
