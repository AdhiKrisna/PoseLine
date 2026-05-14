import SwiftUI
import PencilKit

struct DrawingCanvasView: UIViewRepresentable {

    @Binding var canvasView: PKCanvasView
    @Binding var toolPicker: PKToolPicker
    let image: UIImage
    @Binding var imageRotationDegrees: Double
    var bottomInset: CGFloat = 110
    private let canvasPadding: CGFloat = CanvasGeometry.defaultCanvasPadding

    func makeCoordinator() -> Coordinator {
        Coordinator(canvasView: canvasView, canvasPadding: canvasPadding)
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()

        toolPicker.setVisible(true, forFirstResponder: canvasView)
        toolPicker.addObserver(canvasView)
        canvasView.becomeFirstResponder()
        context.coordinator.toolPicker = toolPicker

        scrollView.delegate               = context.coordinator
        scrollView.maximumZoomScale       = 10.0
        scrollView.minimumZoomScale       = 0.15
        scrollView.bouncesZoom            = true
        scrollView.alwaysBounceVertical   = true
        scrollView.alwaysBounceHorizontal = true
        scrollView.showsVerticalScrollIndicator   = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInset = UIEdgeInsets(
            top: 0, left: 0, bottom: bottomInset, right: 0
        )

        // outerContainer = seluruh canvas area (gambar + padding)
        let outerContainer = UIView()
        outerContainer.backgroundColor = .clear

        // imageContainer = hanya untuk imageView (visual reference)
        let imageContainer = UIView()
        imageContainer.backgroundColor = .clear
        imageContainer.isUserInteractionEnabled = false // ← tidak intercept touch

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleToFill

        // canvasView ga di dalam imageContainer —
        // langsung di outerContainer agar bisa gambar di seluruh area
        canvasView.backgroundColor = .clear
        canvasView.drawingPolicy   = .anyInput

        imageContainer.addSubview(imageView)
        outerContainer.addSubview(imageContainer) // gambar dulu (layer bawah)
        outerContainer.addSubview(canvasView)      // canvas di atas (layer atas)
        scrollView.addSubview(outerContainer)

        context.coordinator.outerContainer = outerContainer
        context.coordinator.imageContainer = imageContainer
        context.coordinator.imageView      = imageView
        context.coordinator.sourceImage    = image
        context.coordinator.bottomInset    = bottomInset
        context.coordinator.imageRotationDegrees = imageRotationDegrees

        DispatchQueue.main.async {
            self.layoutCanvas(scrollView: scrollView, coordinator: context.coordinator)
        }

        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleUndo)
        )
        doubleTap.numberOfTouchesRequired = 2
        doubleTap.numberOfTapsRequired    = 1
        canvasView.addGestureRecognizer(doubleTap)

        return scrollView
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        context.coordinator.canvasView = canvasView
        context.coordinator.sourceImage = image
        context.coordinator.bottomInset = bottomInset
        context.coordinator.imageRotationDegrees = imageRotationDegrees
        context.coordinator.imageView?.image = image

        DispatchQueue.main.async {
            self.layoutCanvas(
                scrollView: uiView,
                coordinator: context.coordinator
            )
        }
    }

    static func dismantleUIView(
        _ uiView: UIScrollView,
        coordinator: Coordinator
    ) {
        coordinator.canvasView.resignFirstResponder()
        coordinator.toolPicker?.removeObserver(coordinator.canvasView)
    }

    private func layoutCanvas(scrollView: UIScrollView, coordinator: Coordinator) {
        guard
            let outer   = coordinator.outerContainer,
            let inner   = coordinator.imageContainer,
            let imgView = coordinator.imageView,
            let img     = coordinator.sourceImage
        else { return }

        var viewportSize = scrollView.bounds.size
        if viewportSize.width == 0 || viewportSize.height == 0 {
            viewportSize = scrollView.window?.windowScene?.screen.bounds.size
                ?? UIScreen.main.bounds.size
        }
        let requiresRelayout = !coordinator.didPerformInitialLayout
            || coordinator.lastViewportSize != viewportSize
            || coordinator.lastImageSize != img.size
            || coordinator.lastRotationDegrees != coordinator.imageRotationDegrees
            || coordinator.lastBottomInset != bottomInset

        guard requiresRelayout else { return }

        let metrics = CanvasGeometry.layoutMetrics(
            for: img.size,
            viewportSize: viewportSize,
            bottomInset: bottomInset,
            canvasPadding: canvasPadding,
            rotationDegrees: coordinator.imageRotationDegrees
        )

        // outerContainer = total area
        outer.frame = CGRect(origin: .zero, size: metrics.totalCanvasSize)

        // imageContainer di tengah outerContainer (area gambar saja)
        inner.frame = metrics.imageFrameInCanvas
        imgView.bounds = CGRect(origin: .zero, size: metrics.displayedImageSize)
        imgView.center = CGPoint(
            x: inner.bounds.midX,
            y: inner.bounds.midY
        )
        imgView.transform = CGAffineTransform(
            rotationAngle: CanvasGeometry.radians(
                from: coordinator.imageRotationDegrees
            )
        )

        // canvasView = SELURUH outerContainer (bukan hanya area gambar)
        canvasView.frame = CGRect(origin: .zero, size: metrics.totalCanvasSize)

        let currentZoomScale = coordinator.didPerformInitialLayout
            ? scrollView.zoomScale
            : 1.0
        scrollView.contentSize = metrics.totalCanvasSize
        scrollView.zoomScale = currentZoomScale

        coordinator.didPerformInitialLayout = true
        coordinator.lastViewportSize = viewportSize
        coordinator.lastImageSize = img.size
        coordinator.lastRotationDegrees = coordinator.imageRotationDegrees
        coordinator.lastBottomInset = bottomInset
        coordinator.scrollToImageCenter(
            scrollView: scrollView,
            imageBoundsSize: metrics.displayedRotatedBoundsSize
        )
    }

    // MARK: - Coordinator
    class Coordinator: NSObject, UIScrollViewDelegate {

        var canvasView:     PKCanvasView
        var outerContainer: UIView?
        var imageContainer: UIView?
        var imageView:      UIImageView?
        var sourceImage:    UIImage?
        var bottomInset:    CGFloat = 110
        var imageRotationDegrees: Double = 0
        weak var toolPicker: PKToolPicker?
        var didPerformInitialLayout = false
        var lastViewportSize: CGSize = .zero
        var lastImageSize: CGSize = .zero
        var lastRotationDegrees: Double = 0
        var lastBottomInset: CGFloat = 110
        let canvasPadding:  CGFloat

        init(canvasView: PKCanvasView, canvasPadding: CGFloat) {
            self.canvasView   = canvasView
            self.canvasPadding = canvasPadding
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            outerContainer
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            centerOuter(scrollView)
        }

        func centerOuter(_ scrollView: UIScrollView) {
            guard let outer = outerContainer else { return }
            let scrollW  = scrollView.bounds.width
            let scrollH  = scrollView.bounds.height - bottomInset
            let contentW = outer.frame.width
            let contentH = outer.frame.height
            let offsetX  = max((scrollW - contentW) / 2, 0)
            let offsetY  = max((scrollH - contentH) / 2, 0)
            outer.center = CGPoint(
                x: contentW / 2 + offsetX,
                y: contentH / 2 + offsetY
            )
        }

        func scrollToImageCenter(
            scrollView: UIScrollView,
            imageBoundsSize: CGSize
        ) {
            let viewportW = scrollView.bounds.width
            let viewportH = scrollView.bounds.height - bottomInset
            let imgCenterX = canvasPadding + imageBoundsSize.width  / 2
            let imgCenterY = canvasPadding + imageBoundsSize.height / 2
            let offsetX = imgCenterX - viewportW / 2
            let offsetY = imgCenterY - viewportH / 2
            scrollView.setContentOffset(CGPoint(x: offsetX, y: offsetY), animated: false)
        }

        @objc func handleUndo() {
            canvasView.undoManager?.undo()
        }
    }
}
