import SwiftUI
internal import Combine

/// Reusable loading overlay with white background, animation, and text
/// Uses the existing app color palette from Color+Extension
struct LoadingOverlay: View {
    let message: String
    var submessage: String? = nil
    
    @State private var isAnimating = false
    @State private var dotCount = 0
    
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    
    var body: some View {
        ZStack {
            // Semi-transparent backdrop
            Color.white.opacity(0.92)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                // Animated rings
                ZStack {
                    // Outer ring
                    Circle()
                        .stroke(Color.blueLight.opacity(0.3), lineWidth: 4)
                        .frame(width: 64, height: 64)
                    
                    // Spinning arc
                    Circle()
                        .trim(from: 0, to: 0.3)
                        .stroke(
                            LinearGradient(
                                colors: [Color.bluePrimary, Color.blueLight],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .frame(width: 64, height: 64)
                        .rotationEffect(.degrees(isAnimating ? 360 : 0))
                        .animation(.linear(duration: 1.0).repeatForever(autoreverses: false), value: isAnimating)
                    
                    // Inner icon
                    Image(systemName: "pencil.and.outline")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(.bluePrimary)
                        .scaleEffect(isAnimating ? 1.05 : 0.95)
                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isAnimating)
                }
                
                VStack(spacing: 6) {
                    Text(message + String(repeating: ".", count: dotCount))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.textPrimary)
                    
                    if let sub = submessage {
                        Text(sub)
                            .font(.system(size: 13))
                            .foregroundColor(.textSecondary)
                    }
                }
            }
            .padding(40)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.surface)
                    .shadow(color: Color.bluePrimary.opacity(0.08), radius: 20, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.border, lineWidth: 1)
            )
        }
        .onAppear { isAnimating = true }
        .onReceive(timer) { _ in
            dotCount = (dotCount + 1) % 4
        }
    }
}
