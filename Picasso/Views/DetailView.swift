import SwiftUI
import PencilKit
import SwiftData

struct DetailView: View {
    @Environment(\.modelContext) var modelContext
    @Query(sort: \Category.name) var categoriesList: [Category]
    @Environment(\.dismiss) var dismiss
    
    let item: PoseItem
    
    @State var canvasView = PKCanvasView()
    @State var toolPicker = PKToolPicker()
    @State var imageRotationDegrees: Double = 0
    
    @State var isSaving = false
    @State var showUpdateSheet = false
    @State var poseTitle: String = ""
    @State var savedPoseTitle = ""
    @State var selectedCategory: Category? = nil
    @State var showSuccessToast = false
    @State var savedCategoryName = ""
    @State var showAddCategoryAlert = false
    @State var newCategoryName = ""
    
    // Export state
    @State var export = ExportState()
    
    var body: some View {
        VStack {
            ZStack(alignment: .bottom) {
                ZStack {
                    if let uiImage = loadImageFromLocal(item.imageName) {
                        DrawingCanvasView(
                            canvasView: $canvasView,
                            toolPicker: $toolPicker,
                            image: uiImage,
                            imageRotationDegrees: $imageRotationDegrees
                        )
                    }
                }
                ZStack(alignment: .bottom) {
                    actionButtons
                }
                
                // Floating Original Image Preview
//                FloatingPreview(image: {
//                    if let data = item.referenceImageData {
//                        return UIImage(data: data)
//                    }
//                    return nil
//                }())
                FloatingPreview(
                    image: item.referenceImageData
                        .flatMap { UIImage(data: $0) }
                )
                .frame(maxWidth: .infinity,
                       maxHeight: .infinity,
                       alignment: .topTrailing)
                .padding(16)
            }
        }
        .navigationTitle(poseTitle)
        .background(Color.background)
        .onAppear {
            selectedCategory = item.category
            poseTitle = item.title
            imageRotationDegrees = item.imageRotationDegrees
            loadDrawing()
        }
        .sheet(isPresented: $showUpdateSheet) {
            updateSheet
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
                LoadingOverlay(message: "Updating pose", submessage: "Please wait...")
            } else if export.isExporting {
                LoadingOverlay(message: "Exporting image", submessage: "Preparing your image...")
            }
        }
    }
}
