import DamageEngine
import OSLog
import SwiftUI

@main
struct DPSCalculatorApp: App {
    @State private var launch: AppLaunch
    @State private var video = BackgroundVideoController()
    @State private var audio = AudioService()
    @State private var launchReveal = LaunchReveal()

    init() {
        do {
            let catalog = try ModifierCatalog.bundled()
            let weapons = try WeaponCatalog.bundled()
            launch = .ready(CalculatorStore(catalog: catalog, weapons: weapons, stateStore: UserDefaultsCalculatorStateStore()))
        } catch {
            Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "launch")
                .fault("Bundled game data failed to load: \(error.localizedDescription, privacy: .public)")
            launch = .failed(error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(launch: launch, video: video, audio: audio, launchReveal: launchReveal)
                .preferredColorScheme(.dark)
                .tint(Color.shdOrange)
        }
    }
}

enum AppLaunch {
    case ready(CalculatorStore)
    case failed(String)
}
