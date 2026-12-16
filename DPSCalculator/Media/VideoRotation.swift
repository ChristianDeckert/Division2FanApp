import Foundation

enum BackgroundVideo: String, CaseIterable {
    case darkzoneEast = "division2-dz-east"
    case streets = "division2-streets"
    case night = "division2-night"

    var url: URL? {
        Bundle.main.url(forResource: rawValue, withExtension: "mov")
    }
}

enum VideoRotation {
    /// Same order as v1 so existing users continue their rotation: the value stored under
    /// `recentVideo` is the raw name of the last video played.
    static func next(after recent: String?) -> BackgroundVideo {
        switch recent.flatMap(BackgroundVideo.init(rawValue:)) {
        case .darkzoneEast: .streets
        case .streets: .night
        case .night, nil: .darkzoneEast
        }
    }
}
