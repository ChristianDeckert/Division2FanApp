import DamageEngine
import SwiftUI

/// The A–D build chips at the top of the calculator and the actions for each build. Long-press a
/// chip for the actions of that build; the menu button acts on the selected one.
struct BuildBar: View {
    private struct Duplication {
        let source: BuildSlot
        let target: BuildSlot
    }

    @Environment(CalculatorStore.self) private var store
    @Environment(BuildImportRouter.self) private var importRouter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsCompare = false
    @State private var renaming: BuildSlot?
    @State private var nameDraft = ""
    @State private var resetting: BuildSlot?
    @State private var replacing: Duplication?
    @State private var resetCount = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if dynamicTypeSize.isAccessibilitySize {
                chips
                HStack(spacing: Theme.Spacing.xs) {
                    compareButton
                    actionsMenu
                }
            } else {
                HStack(spacing: Theme.Spacing.xs) {
                    chips
                    compareButton
                    actionsMenu
                }
            }
            caption
        }
        .hudPanel(padding: Theme.Spacing.s)
        .sheet(isPresented: $showsCompare) {
            CompareSheet()
        }
        .alert(Text("Rename build"), isPresented: isPresented($renaming), presenting: renaming) { slot in
            TextField(text: $nameDraft, prompt: Text(slot.title)) {
                Text("Name")
            }
            Button {
                store.rename(slot, to: nameDraft)
            } label: {
                Text("Save")
            }
            Button(role: .cancel) {} label: {
                Text("Cancel")
            }
        } message: { slot in
            Text("Leave the name empty to call it \(slot.title).")
        }
        .confirmationDialog(Text("Reset this build?"), isPresented: isPresented($resetting),
                            titleVisibility: .visible, presenting: resetting) { slot in
            Button(role: .destructive) {
                store.resetBuild(slot)
                resetCount += 1
            } label: {
                Text("Reset \(slot.title)")
            }
        } message: { slot in
            Text("\(slot.title) goes back to the example values and loses its name.")
        }
        .confirmationDialog(Text("Replace this build?"), isPresented: isPresented($replacing),
                            titleVisibility: .visible, presenting: replacing) { duplication in
            Button(role: .destructive) {
                store.duplicate(duplication.source, into: duplication.target)
            } label: {
                Text("Replace \(duplication.target.title)")
            }
        } message: { duplication in
            Text("\(duplication.target.title) is replaced by a copy of \(duplication.source.title).")
        }
        .sensoryFeedback(.selection, trigger: store.selectedSlot)
        .sensoryFeedback(.success, trigger: resetCount)
    }

    private var chips: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(BuildSlot.allCases) { slot in
                BuildChip(slot: slot, name: store.build(in: slot).name, isSelected: slot == store.selectedSlot,
                          isEmpty: store.isEmpty(slot)) {
                    store.selectBuild(slot)
                }
                .contextMenu {
                    if slot == store.selectedSlot || !store.isEmpty(slot) {
                        actions(for: slot)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var caption: some View {
        let slot = store.selectedSlot
        if let name = store.currentBuild.name {
            Text(verbatim: name)
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextPrimary)
        } else if store.isEmpty(slot) {
            Text("Example values. Change any of them to keep this build in slot \(slot.rawValue).")
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
        }
    }

    private var compareButton: some View {
        Button {
            showsCompare = true
        } label: {
            BarIcon(systemName: "chart.bar.xaxis")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Compare builds"))
        .accessibilityIdentifier("compareBuilds")
    }

    private var actionsMenu: some View {
        Menu {
            actions(for: store.selectedSlot)
            Divider()
            Button {
                importRouter.request = BuildImportRouter.Request(link: nil)
            } label: {
                Label { Text("Import build") } icon: { Image(systemName: "square.and.arrow.down") }
            }
            .accessibilityIdentifier("importBuild")
        } label: {
            BarIcon(systemName: "ellipsis")
        }
        .accessibilityLabel(Text("Build actions"))
        .accessibilityIdentifier("buildActions")
    }

    @ViewBuilder
    private func actions(for slot: BuildSlot) -> some View {
        Button {
            nameDraft = store.build(in: slot).name ?? ""
            renaming = slot
        } label: {
            Label { Text("Rename") } icon: { Image(systemName: "pencil") }
        }
        Menu {
            ForEach(BuildSlot.allCases.filter { $0 != slot }) { target in
                Button {
                    duplicate(slot, into: target)
                } label: {
                    Text(target.title)
                    if let name = store.build(in: target).name, !store.isEmpty(target) {
                        Text(verbatim: name)
                    } else if store.isEmpty(target) {
                        Text("Empty")
                    }
                }
            }
        } label: {
            Label { Text("Duplicate to") } icon: { Image(systemName: "plus.square.on.square") }
        }
        if let url = store.shareURL(for: slot) {
            let title = shareTitle(for: slot)
            ShareLink(item: url, subject: title,
                      message: Text("Open this link on an iPhone with DPS Calculator to import the build."),
                      preview: SharePreview(title)) {
                Label { Text("Share build") } icon: { Image(systemName: "square.and.arrow.up") }
            }
        } else {
            Button {} label: {
                Label { Text("This build can't be shared") } icon: { Image(systemName: "exclamationmark.triangle") }
            }
            .disabled(true)
        }
        Button(role: .destructive) {
            resetting = slot
        } label: {
            Label { Text("Reset build") } icon: { Image(systemName: "arrow.counterclockwise") }
        }
    }

    private func shareTitle(for slot: BuildSlot) -> Text {
        store.build(in: slot).name.map { Text(verbatim: $0) } ?? Text(slot.title)
    }

    private func duplicate(_ source: BuildSlot, into target: BuildSlot) {
        if store.isEmpty(target) {
            store.duplicate(source, into: target)
        } else {
            replacing = Duplication(source: source, target: target)
        }
    }

    private func isPresented<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding {
            value.wrappedValue != nil
        } set: { isPresented in
            if !isPresented { value.wrappedValue = nil }
        }
    }
}

private struct BuildChip: View {
    let slot: BuildSlot
    let name: String?
    let isSelected: Bool
    let isEmpty: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: slot.rawValue)
                .font(.hudHeadline)
                .foregroundStyle(labelColor)
                .frame(maxWidth: .infinity, minHeight: 44)
                .modifier(ChipBackground(isSelected: isSelected))
                .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(slot.title))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("buildChip-\(slot.rawValue)")
    }

    private var labelColor: Color {
        if isSelected { return .black }
        return isEmpty ? .hudTextSecondary : .hudTextPrimary
    }

    private var accessibilityValue: Text {
        if let name, !isEmpty { return Text(verbatim: name) }
        return isEmpty ? Text("Empty") : Text(verbatim: "")
    }
}

private struct BarIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.body.weight(.bold))
            .foregroundStyle(Color.hudTextPrimary)
            .frame(minWidth: 44, minHeight: 44)
            .hudGlass()
            .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius))
    }
}
