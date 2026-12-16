import Foundation
import Observation

/// Opens the import sheet, for a link the player pastes or a share link the app was opened with.
@Observable
final class BuildImportRouter {
    struct Request: Identifiable {
        let id = UUID()
        /// The link to read right away; `nil` asks for one to be pasted.
        let link: String?
    }

    var request: Request?
}
