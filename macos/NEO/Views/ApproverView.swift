import SwiftUI

/// The menu's dialog for the approver (spec 008 contracts/ui-surface.md, *Menu*). Every text is a plain string.
struct ApproverView: View {
  let model: ApproverViewModel
  @FocusState private var isFocused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Text(verbatim: model.projectLabel).foregroundStyle(.secondary)
        Text(verbatim: model.projectText)
      }
      .accessibilityElement(children: .combine)
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: model.nameLabel).foregroundStyle(.secondary)
          .accessibilityHidden(true)
        // An empty title: macOS would show it again inside the empty field.
        TextField(text: Binding(get: { model.name }, set: model.type)) { Text(verbatim: "") }
          .labelsHidden()
          .textFieldStyle(.roundedBorder)
          .focused($isFocused)
          .accessibilityLabel(Text(verbatim: model.nameLabel))
          .accessibilityHint(Text(verbatim: model.originText))
        Text(verbatim: model.originText).font(.caption).foregroundStyle(.secondary)
      }
      HStack {
        if model.offersGit {
          Button {
            model.useGit()
          } label: {
            Text(verbatim: model.useGitTitle)
          }
        }
        Spacer()
        Button {
          model.close()
        } label: {
          Text(verbatim: model.cancelTitle)
        }
        Button {
          model.save()
        } label: {
          Text(verbatim: model.saveTitle)
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!model.canSave)
      }
    }
    .padding(20)
    .frame(width: 440, alignment: .leading)
    .fixedSize(horizontal: false, vertical: true)
    .onAppear { isFocused = true }
  }
}
