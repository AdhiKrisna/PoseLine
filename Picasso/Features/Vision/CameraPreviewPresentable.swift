import SwiftUI
import AVFoundation
import UIKit

extension Notification.Name {
    static let triggerCapture = Notification.Name("triggerCapture")
}

struct CameraPreviewRepresentable: UIViewControllerRepresentable {
    
    var onCapture: (UIImage) -> Void
    // Sama seperti pattern onReady di ARKit lama
    var onReady: (@escaping () -> Void) -> Void
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    func makeUIViewController(context: Context) -> CameraPreviewViewController {
        let vc = CameraPreviewViewController()
        vc.onCapture = onCapture
        context.coordinator.vc = vc
        
        // Kirim trigger function ke SwiftUI, sama seperti ARKit lama
        DispatchQueue.main.async {
            onReady {
                vc.takePhoto()
            }
        }
        
        return vc
    }
    
    func updateUIViewController(_ uiViewController: CameraPreviewViewController, context: Context) {}
    
    class Coordinator {
        var vc: CameraPreviewViewController?
    }
}

class CameraPreviewViewController: UIViewController {
    
    var onCapture: ((UIImage) -> Void)?
    
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let output = AVCapturePhotoOutput()
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupSession()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Update frame setiap layout berubah (termasuk saat rotate)
        previewLayer?.frame = view.bounds
        updatePreviewOrientation()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                self.session.startRunning()
            }
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning {
            session.stopRunning()
        }
    }
    
    // Izinkan semua orientasi
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .all
    }
    
    override var shouldAutorotate: Bool {
        return true
    }
    
    // MARK: - Setup
    
    private func setupSession() {
        session.sessionPreset = .photo
        
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video,
                                                   position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input),
              session.canAddOutput(output) else {
            print("Camera setup failed")
            return
        }
        
        session.addInput(input)
        session.addOutput(output)
        
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        self.previewLayer = layer
        
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
    }
    
    // MARK: - Orientation
    
    private func updatePreviewOrientation() {
        guard let connection = previewLayer?.connection,
              connection.isVideoRotationAngleSupported(0) else { return }
        
        let angle = videoRotationAngle(for: UIDevice.current.orientation)
        if connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
    }
    
    private func videoRotationAngle(for deviceOrientation: UIDeviceOrientation) -> CGFloat {
        switch deviceOrientation {
        case .portrait:           return 90
        case .portraitUpsideDown: return 270
        case .landscapeLeft:      return 0
        case .landscapeRight:     return 180
        default:                  return 90
        }
    }
    
    // MARK: - Capture
    
    func takePhoto() {
        // Set orientasi yang benar pada connection sebelum capture
        if let photoConnection = output.connection(with: .video) {
            let angle = videoRotationAngle(for: UIDevice.current.orientation)
            if photoConnection.isVideoRotationAngleSupported(angle) {
                photoConnection.videoRotationAngle = angle
            }
        }
        
        let settings = AVCapturePhotoSettings()
        output.capturePhoto(with: settings, delegate: self)
    }
}


extension CameraPreviewViewController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            print("Photo capture failed: \(error?.localizedDescription ?? "unknown")")
            return
        }
        
        DispatchQueue.main.async {
            self.onCapture?(image)
        }
    }
}
