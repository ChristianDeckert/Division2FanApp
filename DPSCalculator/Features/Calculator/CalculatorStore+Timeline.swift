import DamageEngine
import Foundation
import OSLog

extension CalculatorStore {
    /// DPS over time for the current build on the selected target.
    func timeline(seconds: Int) -> Result<DamageTimeline, TimelineError> {
        do {
            return .success(try DamageEngine.timeline(input, modifiers: activeModifiers, options: options,
                                                      target: selectedTarget, seconds: seconds))
        } catch {
            logger.error("DPS over time failed: \(String(describing: error), privacy: .public)")
            return .failure(error)
        }
    }
}
