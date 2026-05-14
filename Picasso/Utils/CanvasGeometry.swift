import CoreGraphics

struct CanvasLayoutMetrics: Sendable {
    let displayedImageSize: CGSize
    let displayedRotatedBoundsSize: CGSize
    let imageFrameInCanvas: CGRect
    let totalCanvasSize: CGSize

    var imageCenterInCanvas: CGPoint {
        CGPoint(x: imageFrameInCanvas.midX, y: imageFrameInCanvas.midY)
    }
}

enum CanvasGeometry: Sendable {
    static let defaultBottomInset: CGFloat = 110
    static let defaultCanvasPadding: CGFloat = 600

    nonisolated static func normalizedRotationDegrees(_ degrees: Double) -> Double {
        let normalized = degrees.truncatingRemainder(dividingBy: 360)
        return normalized >= 0 ? normalized : normalized + 360
    }

    nonisolated static func radians(from degrees: Double) -> CGFloat {
        CGFloat(degrees) * .pi / 180
    }

    nonisolated static func rotatedBoundingSize(
        for size: CGSize,
        rotationDegrees: Double
    ) -> CGSize {
        let radians = radians(from: rotationDegrees)
        let cosine = abs(cos(radians))
        let sine = abs(sin(radians))

        return CGSize(
            width: size.width * cosine + size.height * sine,
            height: size.width * sine + size.height * cosine
        )
    }

    nonisolated static func layoutMetrics(
        for sourceImageSize: CGSize,
        viewportSize: CGSize,
        bottomInset: CGFloat = defaultBottomInset,
        canvasPadding: CGFloat = defaultCanvasPadding,
        rotationDegrees: Double
    ) -> CanvasLayoutMetrics {
        let rotatedSourceBounds = rotatedBoundingSize(
            for: sourceImageSize,
            rotationDegrees: rotationDegrees
        )

        let usableHeight = max(viewportSize.height - bottomInset, 1)
        let scaleW = viewportSize.width / max(rotatedSourceBounds.width, 1)
        let scaleH = usableHeight / max(rotatedSourceBounds.height, 1)
        let fitScale = min(scaleW, scaleH)

        let displayedImageSize = CGSize(
            width: sourceImageSize.width * fitScale,
            height: sourceImageSize.height * fitScale
        )
        let displayedRotatedBoundsSize = CGSize(
            width: rotatedSourceBounds.width * fitScale,
            height: rotatedSourceBounds.height * fitScale
        )
        let imageFrameInCanvas = CGRect(
            x: canvasPadding,
            y: canvasPadding,
            width: displayedRotatedBoundsSize.width,
            height: displayedRotatedBoundsSize.height
        )
        let totalCanvasSize = CGSize(
            width: displayedRotatedBoundsSize.width + (canvasPadding * 2),
            height: displayedRotatedBoundsSize.height + (canvasPadding * 2)
        )

        return CanvasLayoutMetrics(
            displayedImageSize: displayedImageSize,
            displayedRotatedBoundsSize: displayedRotatedBoundsSize,
            imageFrameInCanvas: imageFrameInCanvas,
            totalCanvasSize: totalCanvasSize
        )
    }

    nonisolated static func drawingRotationTransform(
        sourceImageSize: CGSize,
        viewportSize: CGSize,
        fromRotationDegrees: Double,
        toRotationDegrees: Double,
        bottomInset: CGFloat = defaultBottomInset,
        canvasPadding: CGFloat = defaultCanvasPadding
    ) -> CGAffineTransform {
        let oldMetrics = layoutMetrics(
            for: sourceImageSize,
            viewportSize: viewportSize,
            bottomInset: bottomInset,
            canvasPadding: canvasPadding,
            rotationDegrees: fromRotationDegrees
        )
        let newMetrics = layoutMetrics(
            for: sourceImageSize,
            viewportSize: viewportSize,
            bottomInset: bottomInset,
            canvasPadding: canvasPadding,
            rotationDegrees: toRotationDegrees
        )
        let deltaRadians = radians(from: toRotationDegrees - fromRotationDegrees)
        let oldCenter = oldMetrics.imageCenterInCanvas
        let newCenter = newMetrics.imageCenterInCanvas

        return CGAffineTransform.identity
            .translatedBy(x: newCenter.x, y: newCenter.y)
            .rotated(by: deltaRadians)
            .translatedBy(x: -oldCenter.x, y: -oldCenter.y)
    }
}
