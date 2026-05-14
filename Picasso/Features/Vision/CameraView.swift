import SwiftUI
import Vision
import UIKit

// MARK: - Main View

struct CameraView: View {
    
    @State var capturedImage: UIImage?
    @State var poseOutlineImage: UIImage?
    @State var showPreview = false
    @State var goToCanvas = false
    @State var isProcessing = false
    @State var showImagePicker = false
    @State var processingError: String?
    @State var previewRotation: Double = 0
    
    @State var triggerCapture: (() -> Void)?
    var onFinished: (() -> Void)? = nil
    
    var body: some View {
        ZStack {
            CameraPreviewRepresentable(
                onCapture: { image in
                    handleCapturedImage(image)
                },
                onReady: { trigger in
                    self.triggerCapture = trigger
                }
            )
            .ignoresSafeArea()
            .opacity(showPreview ? 0 : 1)
            
            // Preview setelah capture
            if let image = capturedImage, showPreview {
                previewLayer(image: image)
            }
            
            // Controls
            VStack {
                Spacer()
                
                if !isProcessing {
                    if showPreview {
                        previewButtons
                    } else {
                        bottomControls
                    }
                }
            }
            
            if isProcessing {
                LoadingOverlay(message: "Detecting pose", submessage: "This might take a few seconds...")
            }
            
            // Error toast
            if let error = processingError {
                errorToast(message: error)
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView { image in
                showImagePicker = false
                handleCapturedImage(image)
            }
            
        }

        .navigationDestination(isPresented: $goToCanvas) {
            if let outlineImage = poseOutlineImage {
                CanvasView(image: outlineImage, originalImage: capturedImage, initialRotation: previewRotation, onFinished: onFinished)
            } else if let original = capturedImage {
                CanvasView(image: original, originalImage: original, initialRotation: previewRotation, onFinished: onFinished)
            }
        }
    }
}
