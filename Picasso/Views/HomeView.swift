import SwiftUI
import PhotosUI
import SwiftData
import Vision

struct HomeView: View {
    
    let columns = [
        GridItem(.adaptive(minimum: 325), spacing: 8)
    ]
    
    // MARK: - SWIFTDATA
    @Environment(\.modelContext) var modelContext
    // Mengambil data kategori (urut abjad) & pose (urut nama)
    @Query(sort: \Category.name) var categories: [Category]
    
    @Query var allPoses: [PoseItem]
    
    // State utk kategori
    @State var selectedCategory: String? = "All"
    @State var categoryToDelete: Category?
    @State var showAddCategorySheet = false
    @State var isExpandedCategoryBar = false
    @State var newCategoryName = ""
    @State var showDeleteDialog = false
    
    //floating action button add
    @State var showAddFAB = false
    
    //pose item
    @State var itemToDelete: PoseItem? = nil
    @State var showDeletePoseDialog = false
    @State var showEditSheet = false
    @State var itemToEdit: PoseItem? = nil
    @State var poseTitle: String = ""
    @State var selectedCategoryForEdit: Category?
    
    // preview and go to another page
    @State var showPreview = false
    @State var goToCanvas = false
    @State var goToCamera = false
    // prosesing galeri ke Vision
    @State var isProcessingGallery = false
    @State var previewRotation: Double = 0
    
    @State var showImagePicker = false
    @State var selectedImage: UIImage?
    @State var selectedItem: PhotosPickerItem?
    @State var poseOutlineImage: UIImage?
     
    var filteredItems: [PoseItem] { // computed variable
        if selectedCategory == nil || selectedCategory == "All" {
            return allPoses
        }
        // flter bdsrkn nama kategori yang ada di objek PoseItem
        return allPoses.filter { $0.category?.name == selectedCategory }
    }
    var body: some View {
        NavigationStack {
            VStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HStack {
                            categoryBar
                            Spacer()
                            addPoseFAB
                        }
                        
                        Text("Pose Library")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.textPrimary)
                        
                        if filteredItems.isEmpty {
                            emptyPoseCard
                        } else {
                            poseLibraryGrid
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 24)
                }
            }
            .background(Color.background)
            .overlay { previewOverlay }
            .navigationDestination(isPresented: $goToCanvas) {
                if let image = selectedImage {
                    CanvasView(image: poseOutlineImage ?? image, originalImage: image, initialRotation: previewRotation)
                }
            }
            .navigationDestination(isPresented: $goToCamera) {
                CameraView(onFinished: {
                    goToCamera = false  // langsung balik ke HomeView
                })
            }
            
            //  konfirmasi Delete Pose
            .confirmationDialog(
                "Delete this pose?",
                isPresented: $showDeletePoseDialog,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let item = itemToDelete {
                        deletePoseItem(item)
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This pose will be permanently removed.")
            }
            
            // Sheet Edit Pose
            .sheet(isPresented: $showEditSheet, onDismiss: {
                itemToEdit = nil
            }) {
                updateSheet
                    .presentationDetents([.height(320)])
                    .onAppear {
                        if let item = itemToEdit {
                            poseTitle = item.title
                            selectedCategoryForEdit = item.category
                        }
                    }
            }
            
            // Sheet Tambah Kategori
            .sheet(isPresented: $showAddCategorySheet) {
                addCategorySheet
            }
            
            // Dialog Delete Kategori (Jika diperlukan di sini)
            .confirmationDialog(
                "Delete Category?",
                isPresented: $showDeleteDialog,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let category = categoryToDelete {
                        deleteCategory(category)
                    }
                }
            }
            // -------------------------
        }
        .onAppear { setupInitialData() }
        .photosPicker(isPresented: $showImagePicker, selection: $selectedItem, matching: .images)
        .onChange(of: selectedItem) { handlePhotoSelection() }
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: PoseItem.self, Category.self, configurations: config)

    // Insert Mock Data untuk Preview
    let mockCategory = Category(name: "Standing")
    container.mainContext.insert(mockCategory)
    container.mainContext.insert(Category(name: "Sitting"))
    
    let mockPose = PoseItem(title: "Sample Pose", imageName: "sample", category: mockCategory)
    container.mainContext.insert(mockPose)

    return HomeView()
        .modelContainer(container)
//        .environmentObject(NavigationManager()) // Jika pakai Router
}
