//
//  MenuScanner.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//
import UIKit
import Vision

struct ScannedDish: Identifiable {
    let id = UUID()
    var name: String
    var price: String
    var details: String
    var isSelected = true
}

enum MenuScanner {
    static func recognizeLines(in images: [UIImage]) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            var lines: [String] = []
            for image in images {
                guard let cgImage = image.cgImage else { continue }
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                let handler = VNImageRequestHandler(
                    cgImage: cgImage,
                    orientation: CGImagePropertyOrientation(image.imageOrientation)
                )
                try? handler.perform([request])
                let found = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                lines.append(contentsOf: found)
            }
            return lines
        }.value
    }

    /// Lines ending in a price become dishes. Unpriced lines after a dish
    /// become its description. ALL-CAPS lines are treated as section headers.
    static func parse(_ lines: [String]) -> [ScannedDish] {
        let pattern = try! NSRegularExpression(
            pattern: #"^(.*?)[\s\.…·\-–]*\$?\s?(\d{1,3}(?:[.,]\d{2})?)\s*$"#
        )
        var dishes: [ScannedDish] = []

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.count > 2 else { continue }
            let range = NSRange(line.startIndex..., in: line)

            if let match = pattern.firstMatch(in: line, range: range),
               let nameRange = Range(match.range(at: 1), in: line),
               let priceRange = Range(match.range(at: 2), in: line) {
                let name = String(line[nameRange]).trimmingCharacters(in: .whitespaces)
                if name.contains(where: \.isLetter) {
                    dishes.append(ScannedDish(name: name,
                                              price: "$" + String(line[priceRange]),
                                              details: ""))
                    continue
                }
            }

            let isHeader = line == line.uppercased()
            if !isHeader, let last = dishes.indices.last {
                let current = dishes[last].details
                dishes[last].details = current.isEmpty ? line : current + " " + line
            }
        }
        return dishes
    }
}

extension CGImagePropertyOrientation {
    nonisolated init(_ orientation: UIImage.Orientation) { 
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
