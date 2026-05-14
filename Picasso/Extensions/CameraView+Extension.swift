import SwiftUI
import Vision


// MARK: - Subviews
extension CameraView {
    
    func previewLayer(image: UIImage) -> some View {
        ZStack {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .ignoresSafeArea()
            
            if let outline = poseOutlineImage {
                Image(uiImage: outline)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()
            }
        }
        .rotationEffect(.degrees(previewRotation))
    }
    

    var bottomControls: some View {
        HStack(spacing: 20) {
            Button {
                captureFromCamera()
            } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 70, height: 70)
                    .background(Color.white)
                    .clipShape(Circle())
            }
            
            // Balance spacer
            Color.clear
                .frame(width: 52, height: 52)
        }
        .padding(.bottom, 40)
    }
    
    var previewButtons: some View {
        HStack(spacing: 30) {
       
            Button { previewRotation -= 90 } label: {
                Image(systemName: "rotate.left.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.bluePrimary)
                    .clipShape(Circle())
            }
            Button { previewRotation += 90 } label: {
                Image(systemName: "rotate.right.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.bluePrimary)
                    .clipShape(Circle())
            }
            Button { cancel() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.red)
                    .clipShape(Circle())
            }
            
            Button { confirm() } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)
                    .background(Color.green)
                    .clipShape(Circle())
            }
            
         
        }
        .padding(.bottom, 40)
    }
    
    func errorToast(message: String) -> some View {
        VStack {
            Text(message)
                .foregroundColor(.white)
                .font(.system(size: 13))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.red.opacity(0.85))
                .clipShape(Capsule())
                .padding(.top, 60)
            Spacer()
        }
    }
}

// MARK: - Actions
extension CameraView {
    func captureFromCamera() {
        triggerCapture?()
    }
    
    func handleCapturedImage(_ image: UIImage) {
        capturedImage = image
        poseOutlineImage = nil
        showPreview = true
        detectAndRenderPose(from: image)
    }
    
    func cancel() {
        showPreview = false
        capturedImage = nil
        poseOutlineImage = nil
        processingError = nil
        previewRotation = 0
    }
    
    func confirm() {
        guard capturedImage != nil else { return }
        
        if poseOutlineImage != nil {
            // Outline sudah diproses sebelumnya, langsung ke Canvas
            goToCanvas = true
            return
        }
        
        // Fallback: proses ulang jika belum ada outline
        guard let image = capturedImage else { return }
        isProcessing = true
        
        PoseOutlineRenderer.transform(image: image) { outlineImage in
            self.isProcessing = false
            
            if let result = outlineImage {
                self.poseOutlineImage = result
                self.goToCanvas = true
            } else {
                print("No human pose detected")
            }
        }
    }
}

// MARK: - Vision Pose Detection

extension CameraView {
    
    func detectAndRenderPose(from image: UIImage) {
        isProcessing = true
        processingError = nil
        
        // Use full PoseOutlineRenderer.transform for body+face+hand detection
        PoseOutlineRenderer.transform(image: image) { outlineImage in
            self.isProcessing = false
            
            if let outline = outlineImage {
                self.poseOutlineImage = outline
            } else {
                self.showError("No human pose detected in image")
            }
        }
    }
    
    func showError(_ message: String) {
        processingError = message
        // Auto-dismiss setelah 3 detik
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.processingError = nil
        }
    }
}

// MARK: - UIImage orientation helper

extension UIImage {
    var cgImageOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up:            return .up
        case .down:          return .down
        case .left:          return .left
        case .right:         return .right
        case .upMirrored:    return .upMirrored
        case .downMirrored:  return .downMirrored
        case .leftMirrored:  return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default:    return .up
        }
    }
}
