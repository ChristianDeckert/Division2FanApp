import DamageEngine
import SwiftUI

/// The "Gun" row of the Weapon group. Picking a gun fills class, rate of fire, magazine and
/// reload; editing those afterwards keeps the gun but says which values differ from it.
struct GunPickerRow: View {
    @Environment(CalculatorStore.self) private var store
    @State private var showsPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Button {
                showsPicker = true
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Gun")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                    Spacer()
                    if let weapon = store.selectedWeapon {
                        Text(verbatim: weapon.name)
                            .font(.hudBody)
                            .foregroundStyle(Color.shdOrange)
                            .multilineTextAlignment(.trailing)
                        RarityBadge(rarity: weapon.rarity)
                    } else {
                        Text("Choose")
                            .font(.hudBody)
                            .foregroundStyle(Color.shdOrange)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.shdOrange)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            let edited = store.editedWeaponFields
            if !edited.isEmpty {
                let fields = edited.map { String(localized: $0.title) }.formatted(.list(type: .and))
                Label {
                    Text("Changed since picking the gun: \(fields)")
                } icon: {
                    Image(systemName: "pencil")
                }
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
            }
        }
        .sheet(isPresented: $showsPicker) {
            GunPickerSheet()
        }
    }
}

struct GunPickerSheet: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(AudioService.self) private var audio
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }

    private func guns(of weaponClass: WeaponClass) -> [Weapon] {
        let guns = store.weapons.weapons(of: weaponClass)
        guard !query.isEmpty else { return guns }
        return guns.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(WeaponClass.allCases) { weaponClass in
                    let guns = guns(of: weaponClass)
                    if !guns.isEmpty {
                        Section {
                            ForEach(guns) { gun in
                                GunRow(gun: gun, isSelected: gun == store.selectedWeapon) {
                                    store.applyWeapon(gun)
                                    audio.play(.lootDrop)
                                    dismiss()
                                }
                            }
                        } header: {
                            SheetSectionHeader(title: weaponClass.title)
                        }
                        .listRowBackground(Color.white.opacity(0.06))
                    }
                }

                Section {
                    Text("Picking a gun fills its rate of fire, magazine and reload. Weapon damage and all other stats stay as you entered them.")
                    Text("Data: \(store.weapons.source.title) · \(store.weapons.dataDate)")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
                .listRowBackground(Color.clear)
            }
            .overlay {
                if WeaponClass.allCases.allSatisfy({ guns(of: $0).isEmpty }) {
                    ContentUnavailableView.search(text: query)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.hudPanel)
            .searchable(text: $searchText, prompt: Text("Gun name"))
            .hudSheetTitle("Gun")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        store.clearWeapon()
                    } label: {
                        BarButtonLabel(title: "Clear", systemImage: "minus.circle")
                    }
                    .disabled(store.input.weaponName == nil)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        BarButtonLabel(title: "Done", systemImage: "checkmark", isProminent: true)
                    }
                }
            }
            .hudNavigationBar()
        }
        .presentationBackground(Color.hudPanel)
        .tint(Color.shdOrange)
    }
}

private struct GunRow: View {
    let gun: Weapon
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(verbatim: gun.name)
                            .font(.hudBody)
                            .foregroundStyle(Color.hudTextPrimary)
                        RarityBadge(rarity: gun.rarity)
                    }
                    Text("\(Int(gun.rpm)) RPM · \(Int(gun.magazineSize)) rounds · reload \(gun.reloadSeconds.reloadText)")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.hudTextSecondary)
                }
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.shdOrange)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Small outlined tag for named and exotic guns; regular guns get none.
struct RarityBadge: View {
    let rarity: Weapon.Rarity

    var body: some View {
        if let title = rarity.badgeTitle {
            Text(title)
                .font(.hudCaption)
                .textCase(.uppercase)
                .foregroundStyle(Color.hudTextPrimary)
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(rarity == .exotic ? Color.shdOrange : Color.hudTextSecondary, lineWidth: 1.5)
                )
        }
    }
}
