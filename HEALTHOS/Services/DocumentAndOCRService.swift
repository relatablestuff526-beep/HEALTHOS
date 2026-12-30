import Foundation
import PDFKit
import UIKit
import Vision

public enum DocumentOCRError: Error, LocalizedError {
    case invalidDocumentData
    case ocrFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidDocumentData: return "The provided file is not a supported PDF or image document."
        case .ocrFailed(let msg): return "On-device text recognition failed: \(msg)"
        }
    }
}

public protocol DocumentOCRProcessing: Sendable {
    func extractTextFromPDF(data: Data) throws -> String
    func extractTextFromImage(data: Data) async throws -> String
}

/// On-device PDFKit & Apple Vision OCR processor for medical records and lab documents.
public final class AppleDocumentOCRService: DocumentOCRProcessing, @unchecked Sendable {
    public init() {}

    public func extractTextFromPDF(data: Data) throws -> String {
        guard let document = PDFDocument(data: data) else {
            throw DocumentOCRError.invalidDocumentData
        }
        var pagesText: [String] = []
        for idx in 0..<document.pageCount {
            if let page = document.page(at: idx), let text = page.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                pagesText.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        return pagesText.joined(separator: "\n\n")
    }

    public func extractTextFromImage(data: Data) async throws -> String {
        guard let uiImage = UIImage(data: data), let cgImage = uiImage.cgImage else {
            throw DocumentOCRError.invalidDocumentData
        }
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { req, error in
                if let error {
                    continuation.resume(throwing: DocumentOCRError.ocrFailed(HealthLogger.shared.sanitizedErrorDescription(error)))
                    return
                }
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: DocumentOCRError.ocrFailed(HealthLogger.shared.sanitizedErrorDescription(error)))
            }
        }
    }

    /// Generates a simple PDF from text for testing or exporting scanned notes.
    public static func renderTextToPDF(title: String, body: String) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 18),
                .foregroundColor: UIColor.black
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.darkGray
            ]
            title.draw(in: CGRect(x: 36, y: 36, width: pageRect.width - 72, height: 32), withAttributes: titleAttrs)
            body.draw(in: CGRect(x: 36, y: 78, width: pageRect.width - 72, height: pageRect.height - 114), withAttributes: bodyAttrs)
        }
    }
}
