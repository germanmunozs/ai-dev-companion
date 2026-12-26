import SwiftUI

/// The panel's tabs and rows. A provisional look until ANP-13, made of the system's colors and fonts,
/// which follow light and dark. Every text is a plain string (FR-022).
struct PanelView: View {
  let model: PanelViewModel
  @AccessibilityFocusState private var focusedRow: Int?

  private let shape = RoundedRectangle(cornerRadius: 10)

  var body: some View {
    VStack(spacing: 0) {
      tabs
      Divider()
      rows
    }
    .background(Color(nsColor: .windowBackgroundColor), in: shape)
    .overlay(shape.strokeBorder(Color(nsColor: .separatorColor)))
    .clipShape(shape)
    .overlay(alignment: .bottomTrailing) { updating }
    // VoiceOver starts on the first row of each tab. Its cursor and the highlight follow each other.
    .onAppear { focusedRow = 0 }
    .onChange(of: model.tab) { focusedRow = 0 }
    .onChange(of: model.highlighted) { focusedRow = model.highlighted }
    .onChange(of: focusedRow) { if let focusedRow { model.voiceOverMoved(to: focusedRow) } }
  }

  private var tabs: some View {
    HStack(spacing: 4) {
      ForEach(PanelTab.allCases, id: \.self) { tab in
        let isSelected = tab == model.tab
        Button {
          model.select(tab)
        } label: {
          Text(verbatim: model.title(tab))
            .fontWeight(isSelected ? .semibold : .regular)
            // "Environment" in semibold must fit in a quarter of the panel.
            .lineLimit(1)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background(
              isSelected ? Color(nsColor: .quaternaryLabelColor) : .clear,
              in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
    .font(.callout)
    .padding(8)
  }

  private var rows: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 2) {
          ForEach(Array(model.rows.enumerated()), id: \.offset) { index, row in
            PanelRowView(row: row) { model.activate(row, at: index) }
              .padding(4)
              // The visible focus of the keyboard (FR-018): a border, not only a color.
              .overlay {
                if index == model.highlighted {
                  RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(Color(nsColor: .controlAccentColor), lineWidth: 2)
                }
              }
              .onGeometryChange(for: CGFloat.self) {
                $0.size.height
              } action: {
                model.measured(row: index, height: $0)
              }
              .accessibilityFocused($focusedRow, equals: index)
          }
        }
        .padding(8)
      }
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        model.viewportHeight = $0
      }
      .onChange(of: model.scroll) { scroll(proxy) }
      .onChange(of: model.scrollRequests) { scroll(proxy) }
    }
    // Each tab starts at its top.
    .id(model.tab)
  }

  private func scroll(_ proxy: ScrollViewProxy) {
    let scroll = model.scroll
    proxy.scrollTo(scroll.row, anchor: scroll.anchor.map { UnitPoint(x: 0, y: $0) })
  }

  @ViewBuilder private var updating: some View {
    if let text = model.updatingText {
      Text(verbatim: text)
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color(nsColor: .windowBackgroundColor), in: Capsule())
        .padding(6)
    }
  }
}

/// One row: what it is, its text, never cut, and its button. A row about a feature is itself the button.
struct PanelRowView: View {
  let row: PanelRow
  /// Does the row's action.
  let activate: () -> Void

  var body: some View {
    if row.featureID != nil {
      Button {
        activate()
      } label: {
        content.contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
    } else {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        content
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
        if row.action != nil, let title = row.actionTitle {
          Button {
            activate()
          } label: {
            Text(verbatim: title)
          }
          .controlSize(.small)
          // Several rows can have a "Copy" button.
          .accessibilityHint(Text(verbatim: row.text))
        }
      }
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 2) {
      if let heading = row.heading {
        secondary(heading)
      }
      if let command = row.command {
        Text(verbatim: command)
          .font(.system(.callout, design: .monospaced))
          .textSelection(.enabled)
      } else {
        Text(verbatim: row.text)
          .font(.callout)
      }
      if let detail = row.detail {
        secondary(detail)
      }
      ForEach(Array(zip(row.marks, row.markNames)), id: \.0) { mark, name in
        Label {
          Text(verbatim: name)
        } icon: {
          Image(systemName: symbol(mark))
        }
        .font(.caption.weight(.semibold))
      }
      ForEach(Array(row.notes.enumerated()), id: \.offset) { _, note in
        Text(verbatim: note)
          .font(.caption)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func secondary(_ text: String) -> some View {
    Text(verbatim: text)
      .font(.caption)
      .foregroundStyle(.secondary)
  }

  private func symbol(_ mark: PanelMark) -> String {
    switch mark {
    case .chosen, .chosenAgent: "checkmark.circle.fill"
    case .awaitingReview: "exclamationmark.bubble"
    case .unreadable: "questionmark.circle"
    case .passes: "checkmark"
    case .fails: "xmark.octagon.fill"
    }
  }
}
