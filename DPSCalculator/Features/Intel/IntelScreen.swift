import DamageEngine
import SwiftUI

struct IntelScreen: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(AudioService.self) private var audio
    @AppStorage(SettingsKey.soundtrackEnabled) private var soundtrackEnabled = true
    @AppStorage(SettingsKey.videoEnabled) private var videoEnabled = true

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Image("image-division-logo")
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 64)
                        .accessibilityHidden(true)
                    Text("DPS Calculator")
                        .font(.hudTitle)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.hudTextPrimary)
                    Text("Version \(version)")
                        .font(.hudCaption)
                        .foregroundStyle(Color.hudTextSecondary)
                }
                .hudPanel()

                IntelCard(title: "Disclaimer") {
                    Text("This is a fan project for Tom Clancy's The Division 2 and is not affiliated with Ubisoft, Massive Entertainment or Red Storm. All trademarks belong to their respective owners and are used for informational purposes only.")
                    Text("The source code is open source on GitHub. Ideas and feedback are welcome there.")
                }

                IntelCard(title: "Settings") {
                    Toggle(isOn: $soundtrackEnabled) { Text("Soundtrack") }
                    Toggle(isOn: $videoEnabled) { Text("Background video") }
                }
                .tint(Color.shdOrange)
                .onChange(of: soundtrackEnabled) { _, enabled in
                    if enabled { audio.play(.soundtrack) } else { audio.stop(.soundtrack) }
                }

                IntelCard(title: "How to enter values") {
                    Text("Open the Weapon Stats page in game, outside of combat, and copy the values for the weapon you use. Crit damage already includes the 25\u{00A0}% base, headshot damage the weapon's built-in bonus.")
                    Text("Effects that only apply in combat — talents, gear set bonuses, exotics — are switched on under Modifiers.")
                }

                IntelCard(title: "Formula & data sources") {
                    Text("Ubisoft does not publish the damage formula. This app uses the community model: additive weapon damage, total weapon damage and amplified damage as separate multipliers, crit and headshot damage adding together, and damage to armor or health per hit.")
                    Text("Data: \(store.catalog.gameVersion) · \(store.catalog.dataDate)")
                        .font(.hudCaption)
                        .foregroundStyle(Color.hudTextSecondary)
                    ForEach(store.catalog.sources) { source in
                        LinkRow(title: source.title, subtitle: source.date, url: source.url)
                    }
                    Text("Game data: div2hub/game-data, licensed CC BY 4.0. Inspired by MarcoStyle's DPS sheet.")
                        .font(.hudCaption)
                        .foregroundStyle(Color.hudTextSecondary)
                }

                IntelCard(title: "Links") {
                    ForEach(IntelLink.all) { link in
                        LinkRow(title: String(localized: link.title), subtitle: nil, url: link.url)
                    }
                }
            }
            .padding(Theme.Spacing.m)
        }
        .navigationTitle(Text("Intel"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Intel")
                    .font(.hudHeadline)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.hudTextPrimary)
            }
        }
        .hudNavigationBar()
    }
}

private struct IntelCard<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HUDSectionHeader(title: title)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                content
            }
            .font(.hudLabel)
            .foregroundStyle(Color.hudTextPrimary)
            .hudPanel()
        }
    }
}

private struct LinkRow: View {
    let title: String
    let subtitle: String?
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: Theme.Spacing.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .font(.hudCaption)
                            .foregroundStyle(Color.hudTextSecondary)
                    }
                }
                Spacer(minLength: Theme.Spacing.xs)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.shdOrange)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }
}

struct IntelLink: Identifiable {
    let title: LocalizedStringResource
    let url: URL

    var id: URL { url }

    static let all: [IntelLink] = [
        IntelLink(title: "Source code on GitHub", url: URL(string: "https://github.com/ChristianDeckert/Division2FanApp")!),
        IntelLink(title: "The Division 2 at Ubisoft", url: URL(string: "https://www.ubisoft.com/en-us/game/the-division/the-division-2")!),
        IntelLink(title: "MarcoStyle on YouTube", url: URL(string: "https://www.youtube.com/channel/UCQ6_ekp-uPkM0lOuNPVQLFA")!),
        IntelLink(title: "MarcoStyle's DPS sheet", url: URL(string: "https://drive.google.com/file/d/1zR35ayVY5gGslOoAF5hDkrCL4x0KPn3G/view")!),
        IntelLink(title: "Borda font at MyFonts", url: URL(string: "https://www.myfonts.com/collections/borda-font-the-northern-block")!),
        IntelLink(title: "The author on X", url: URL(string: "https://x.com/machead83")!),
    ]
}
