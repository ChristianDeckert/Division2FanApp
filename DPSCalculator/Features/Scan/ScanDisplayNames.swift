import SwiftUI

extension StatsScanFailure {
    var message: LocalizedStringResource {
        switch self {
        case .unreadableImage:
            "This image couldn't be opened. Try another screenshot."
        case .recognitionFailed:
            "Text recognition failed. Try again."
        case .noText:
            "No text found. Use a sharp screenshot of the Weapon Stats page."
        case .noValues:
            "No Weapon Stats values found. Make sure the labels and their numbers are in the picture."
        case .cameraDenied:
            "Camera access is off. Allow it in Settings to scan with the camera."
        case .cameraRestricted:
            "The camera is restricted on this device."
        case .cameraUnavailable:
            "The camera can't scan right now. Try again or choose a screenshot."
        }
    }
}

extension StatsScan.Issue {
    var message: LocalizedStringResource {
        switch self {
        case .partlyReadableLabel:
            "The label was only partly readable."
        case .unclearLabel:
            "The label could belong to another stat too."
        case .largestNumber:
            "No label next to it: this is the largest number in the picture."
        case .severalValues:
            "Found more than one value. Pick the right one."
        }
    }
}
