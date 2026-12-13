import Foundation
import ImageIO
import Vision
import BudgetKit

/// Reads the text of a screenshot on the phone itself (Apple's Vision text recognition). Nothing leaves the phone.
enum ScreenshotReader {
    enum ReadError: Error { case notAnImage }

    static func pieces(from data: Data) async throws -> [BankNotificationParser.TextPiece] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ReadError.notAnImage }
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            // Numbers and card digits matter more than words, so no word correction.
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-US", "ru-RU"]
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            return (request.results ?? []).compactMap { obs -> BankNotificationParser.TextPiece? in
                guard let text = obs.topCandidates(1).first?.string else { return nil }
                let b = obs.boundingBox // Bottom-left origin, fractions of the picture.
                return BankNotificationParser.TextPiece(text: text, x: Double(b.minX), y: Double(1 - b.maxY),
                                                        width: Double(b.width), height: Double(b.height))
            }
        }.value
    }

    /// When the picture was taken, if the file says so (photos and most screenshots from the Photos app do).
    static func takenDate(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        for value in [exif?[kCGImagePropertyExifDateTimeOriginal], exif?[kCGImagePropertyExifDateTimeDigitized], tiff?[kCGImagePropertyTIFFDateTime]] {
            if let s = value as? String, let d = f.date(from: s) { return d }
        }
        return nil
    }
}

/// A screenshot waiting to be read: from the photo picker, or from the Shortcuts action.
@MainActor
@Observable
final class BankImportInbox {
    static let shared = BankImportInbox()

    struct Request: Identifiable {
        let id = UUID()
        let imageData: Data
    }

    var pending: Request?
    /// Set to open the photo picker for a Birbank screenshot.
    var pickingScreenshot = false
}
