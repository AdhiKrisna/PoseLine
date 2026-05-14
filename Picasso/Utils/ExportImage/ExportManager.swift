import UIKit
import PencilKit

final class ExportManager {
    
    // MARK: - Merge image + drawing (safe to call from any thread)
    nonisolated static func mergedImage(
        baseImage: UIImage,
        drawing: PKDrawing,
        imageFrame: CGRect,
        rotationDegrees: Double,
    ) -> UIImage {
        let originalSize = baseImage.size
        let exportSize = CanvasGeometry.rotatedBoundingSize(
            for: originalSize,
            rotationDegrees: rotationDegrees
        )
        let scaleMultiplier = exportSize.width / max(imageFrame.width, 1)
        let drawingInCanvas = drawing.image(
            from: imageFrame,
            scale: scaleMultiplier
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: exportSize, format: format)
        
        return renderer.image { _ in
            let radians = CanvasGeometry.radians(from: rotationDegrees)
            let ctx = UIGraphicsGetCurrentContext()
            
            let imageRect = CGRect(
                x: -originalSize.width / 2,
                y: -originalSize.height / 2,
                width: originalSize.width,
                height: originalSize.height
            )
            
            ctx?.translateBy(x: exportSize.width / 2, y: exportSize.height / 2)
            ctx?.rotate(by: radians)
            baseImage.draw(in: imageRect)
            ctx?.rotate(by: -radians)
            ctx?.translateBy(x: -exportSize.width / 2, y: -exportSize.height / 2)
            
            drawingInCanvas.draw(in: CGRect(origin: .zero, size: exportSize))
        }
    }
    
    // MARK: - Generate a downscaled thumbnail (max 600px wide)
    nonisolated static func generateThumbnail(
        baseImage: UIImage,
        drawing: PKDrawing,
        imageFrame: CGRect,
        rotationDegrees: Double,
        maxWidth: CGFloat = 600
    ) -> Data? {
        let fullImage = mergedImage(
            baseImage: baseImage,
            drawing: drawing,
            imageFrame: imageFrame,
            rotationDegrees: rotationDegrees
        )
        
        let scale = min(1.0, maxWidth / max(fullImage.size.width, 1))
        let thumbSize = CGSize(
            width: fullImage.size.width * scale,
            height: fullImage.size.height * scale
        )
        
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: thumbSize, format: format)
        let thumbnail = renderer.image { _ in
            fullImage.draw(in: CGRect(origin: .zero, size: thumbSize))
        }
        
        return thumbnail.jpegData(compressionQuality: 0.7)
    }
    
    // MARK: - Save to disk (background-safe karena pure data operation)
    nonisolated static func saveToDisk(image: UIImage, preferredName: String?) -> URL? {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folderURL = documentsURL.appendingPathComponent("PoseLine", isDirectory: true)
        
        do {
            try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
        } catch {
            print("❌ Failed to create PoseLine folder:", error)
            return nil
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let cleaned = preferredName?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let baseName = (cleaned?.isEmpty == false)
            ? cleaned!
            : "PoseLine-\(formatter.string(from: Date()))"
        
        let fileURL = folderURL.appendingPathComponent("\(baseName).png")
        
        guard let data = image.pngData() else { return nil }
        do {
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            print("❌ Failed to write image:", error)
            return nil
        }
    }
    
    // MARK: - Compute imageFrame from explicit parameters (no UIKit traversal)
    nonisolated static func computeImageFrame(
        sourceImageSize: CGSize,
        viewportSize: CGSize,
        rotationDegrees: Double
    ) -> CGRect {
        return CanvasGeometry.layoutMetrics(
            for: sourceImageSize,
            viewportSize: viewportSize,
            rotationDegrees: rotationDegrees
        ).imageFrameInCanvas
    }
    
    // MARK: - Full export flow (render + save — all off main thread)
    nonisolated static func exportImage(
        baseImage: UIImage,
        drawing: PKDrawing,
        imageFrame: CGRect,
        rotationDegrees: Double,
        preferredName: String?
    ) async -> UIImage? {
        // All rendering happens on the calling (background) thread
        let rendered = mergedImage(
            baseImage: baseImage,
            drawing: drawing,
            imageFrame: imageFrame,
            rotationDegrees: rotationDegrees
        )
        
        // Save to disk
        _ = saveToDisk(image: rendered, preferredName: preferredName)
        
        return rendered
    }
}
