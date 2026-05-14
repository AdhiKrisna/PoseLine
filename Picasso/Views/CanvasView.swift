import SwiftUI
import PencilKit
import SwiftData

struct CanvasView: View {
    @Environment(\.modelContext) var modelContext
    @Query(sort: \Category.name) var categoriesList: [Category]
    @Environment(\.dismiss) var dismiss
    
    let image: UIImage
    let originalImage: UIImage?
    
    @State var canvasView = PKCanvasView()
    @State var toolPicker = PKToolPicker()
    @State var imageRotationDegrees: Double
    
    @State var isSaving = false
    
    init(image: UIImage, originalImage: UIImage? = nil, initialRotation: Double = 0, onFinished: (() -> Void)? = nil) {
        self.image = image
        self.originalImage = originalImage
        self._imageRotationDegrees = State(initialValue: initialRotation)
        self.onFinished = onFinished
    }
    
    @State var showSaveSheet = false
    @State var poseTitle: String = ""
    @State var savedPoseTitle = ""
    @State var selectedCategory: Category? = nil
    @State var showSuccessToast = false
    @State var savedCategoryName = ""
    @State var showAddCategoryAlert = false
    @State var newCategoryName = ""
    
    // Export state
    @State var export = ExportState()
    var onFinished: (() -> Void)? = nil
    
    var isFormValid: Bool {
        !poseTitle.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    var body: some View {
        VStack {
            ZStack(alignment: .bottom) {
                DrawingCanvasView(
                    canvasView: $canvasView,
                    toolPicker: $toolPicker,
                    image: image,
                    imageRotationDegrees: $imageRotationDegrees
                )
                actionButtons
            }
            .overlay(alignment: .topTrailing) {
                FloatingPreview(image: originalImage)
                    .padding(.top, 16)
                    .padding(.trailing, 16)
                
            }
        }
        .background(Color.background)
        .onAppear {
            if selectedCategory == nil {
                selectedCategory = categoriesList.first
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            saveSheet
                .presentationDetents([.height(320)])
                .sheet(isPresented: $showAddCategoryAlert) {
                    addCategorySheet
                }
        }
        .sheet(isPresented: $export.showShareSheet, onDismiss: {
            export.reset()
        }) {
            if let img = export.exportedImage {
                ShareSheet(items: [img])
            }
        }
        .overlay { successOverlay }
        .overlay {
            if isSaving {
                LoadingOverlay(message: "Saving pose", submessage: "Please wait...")
            } else if export.isExporting {
                LoadingOverlay(message: "Exporting image", submessage: "Preparing your image...")
            }
        }
    }
}
