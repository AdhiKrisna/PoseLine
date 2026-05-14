import SwiftUI

// Ringan seperti pip WhatsApp — drag smooth, pinch zoom, no toggle
struct FloatingPreview: View {
    let image: UIImage?

    @GestureState private var dragDelta: CGSize = .zero
    @GestureState private var scaleDelta: CGFloat = 1.0
    @GestureState private var rotationDelta: Angle = .zero

    @State private var baseOffset: CGSize = .zero
    @State private var baseScale: CGFloat = 1.0
    @State private var baseRotation: Angle = .zero

    private let bubbleSize: CGFloat = 220
    private let minScale: CGFloat = 0.6
    private let maxScale: CGFloat = 2

    // Nilai live (saat gesture aktif)
    private var liveOffset: CGSize {
        CGSize(
            width:  baseOffset.width  + dragDelta.width,
            height: baseOffset.height + dragDelta.height
        )
    }
    private var liveScale: CGFloat {
        (baseScale * scaleDelta).clamped(to: minScale...maxScale)
    }
    private var liveRotation: Angle {
        baseRotation + rotationDelta
    }

    var body: some View {
        content
            .frame(width: bubbleSize * liveScale,
                   height: bubbleSize * liveScale)
            .clipShape(RoundedRectangle(cornerRadius: 14,
                                            style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
            .offset(liveOffset)
            .rotationEffect(liveRotation)
            // Drag — high-frequency, langsung tanpa delay
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($dragDelta) { val, state, _ in
                        state = val.translation
                    }
                    .onEnded { val in
                        baseOffset = CGSize(
                            width:  baseOffset.width  + val.translation.width,
                            height: baseOffset.height + val.translation.height
                        )
                    }
            )
            // Pinch zoom
            .simultaneousGesture(
                MagnificationGesture()
                    .updating($scaleDelta) { val, state, _ in
                        state = val
                    }
                    .onEnded { val in
                        baseScale = (baseScale * val)
                            .clamped(to: minScale...maxScale)
                    }
            )
            // Two-finger rotation
            .simultaneousGesture(
                RotationGesture()
                    .updating($rotationDelta) { val, state, _ in
                        state = val
                    }
                    .onEnded { val in
                        baseRotation += val
                    }
            )
    }

    @ViewBuilder private var content: some View {
        if let uiImage = image {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()  // fill = selalu penuh, ga ada ruang kosong
        } else {
            Color.black.opacity(0.45)
                .overlay(
                    Image(systemName: "photo")
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.5))
                )
        }
    }
}

// Helper: clamp untuk Comparable
extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
