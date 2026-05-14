import SwiftUI
import PencilKit
import SwiftData

// MARK: - Action Buttons
extension CanvasView {
    
    var actionButtons: some View {
        HStack(spacing: 20) {
            rotateButton(
                systemImage: "rotate.left.fill",
                action: { rotateCanvas(by: -90) }
            )
            
            Button {
                showSaveSheet = true
            } label: {
                Text("Save Pose")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(height: 60)
                    .padding(.horizontal, 20)
                    .background(Color.bluePrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            }
            
            rotateButton(
                systemImage: "rotate.right.fill",
                action: { rotateCanvas(by: 90) }
            )
            
            rotateButton(
                systemImage: "square.and.arrow.up.fill",
                action: exportPoseImage
            )
        }
        .padding(.bottom, 24)
    }
    
    private func rotateButton(
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 60, height: 60)
                .background(Color.bluePrimary)
                .clipShape(Circle())
        }
    }
}

// MARK: - Save Sheet
extension CanvasView {
    var saveSheet: some View {
        VStack(spacing: 0) {
            // HEADER dengan Tombol Close (xmark)
            HStack {
                Button { showSaveSheet = false } label: {
                    Image(systemName: "xmark")
                        .font(.title2).fontWeight(.bold)
                        .padding(8)
                        .background(Color.blueSoft)
                        .foregroundColor(.bluePrimary)
                        .clipShape(Circle())
                }
                
                Spacer()
                
                Text("Save Pose")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.textPrimary)
                
                Spacer()
                
                Button(action: {
                    savePose()
                }) {
                    Text("Save")
                        .font(.title2)
                        .fontWeight(.medium)
                        .padding(.horizontal, 20)
                        .frame(height: 36)
                        .background(
                            !isFormValid
                            ? Color.blueLight.opacity(0.4)
                            : Color.bluePrimary
                        )
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(!isFormValid)
            }
            .padding()
            
            Divider()
            
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("New Sketch Detail")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.textPrimary)
                    
                    Text("Give your sketch a name and choose the category to organize it.")
                        .font(.subheadline)
                        .foregroundColor(.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                VStack(spacing: 16) {
                    TextField("e.g. Standing Pose", text: $poseTitle)
                        .textFieldStyle(.roundedBorder)
                    Menu {
                        Button {
                            showAddCategoryAlert = true
                        } label: {
                            Label("Add New Category", systemImage: "plus.circle")
                        }
                        
                        Divider()
                        
                        // SEKSI LIST KATEGORI
                        Picker("Select Category", selection: $selectedCategory) {
                            ForEach(categoriesList) { category in
                                Text(category.name).tag(Optional(category))
                            }
                        }
                    } label: {
                        categorySelectorLabel
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                
                Spacer()
            }
            .padding(24)
        }
        .background(Color.background)
    }
    
    // Helper untuk label kategori agar kode lebih bersih
    private var categorySelectorLabel: some View {
        HStack {
            Image(systemName: "folder").foregroundColor(.bluePrimary)
            Text(selectedCategory?.name ?? "Select Category")
                .foregroundColor(selectedCategory == nil ? .textMuted : .textPrimary)
            Spacer()
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 14))
                .foregroundColor(.textMuted)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.blueSoft.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blueLight.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - Add Category from Save Sheet
extension CanvasView {
    var addCategorySheet: some View {
        VStack(spacing: 24) {
            // Handle bar manual kalau perlu (atau biarkan .presentationDragIndicator)
            
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("New Category")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.textPrimary)
                    
                    Spacer()
                    
                    Button(action: {
                        addNewCategory()
                    }) {
                        Text("Save")
                            .fontWeight(.medium)
                            .padding(.horizontal, 20)
                            .frame(height: 36)
                            .background(newCategoryName.isEmpty ? Color.gray.opacity(0.3) : Color.bluePrimary)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(newCategoryName.isEmpty)
                }
                
                Text("Create a new pose category to organize your sketches.")
                    .font(.subheadline)
                    .foregroundColor(.textSecondary)
            }
            
            TextField("e.g. Standing", text: $newCategoryName)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words) // Auto huruf besar depan
                .padding(.vertical, 4)
            
            Spacer()
        }
        .padding(24)
        .background(Color.background.ignoresSafeArea())
        .presentationDetents([.fraction(0.35)])
        .presentationDragIndicator(.visible)
    }
    
    // Tambahkan fungsi ini di extension CanvasView
    func addNewCategory() {
        let trimmedName = newCategoryName.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return }
        
        // Simpan ke SwiftData
        if let existing = categoriesList.first(where: { $0.name.lowercased() == trimmedName.lowercased() }) {
            selectedCategory = existing
        } else {
            let newCat = Category(name: trimmedName)
            modelContext.insert(newCat)
            // Pastikan langsung terpilih
            selectedCategory = newCat
        }
        
        // RESET & CLOSE
        newCategoryName = ""
        showAddCategoryAlert = false // Ini yang bikin sheet menutup
    }
}

// MARK: - Success Overlay
extension CanvasView {
    
    var successOverlay: some View {
        Group {
            if showSuccessToast {
                ZStack {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    GeometryReader { geo in
                        VStack(spacing: 20) {
                            
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 60))
                                .foregroundColor(Color.bluePrimary)
                            
                            Text("Your Pose Saved Successfully")
                                .font(.headline)
                                .foregroundColor(.textPrimary)
                            
                            Text("Your new pose name: \(savedPoseTitle) has been saved to \(savedCategoryName) successfully")
                                .font(.subheadline)
                                .foregroundColor(.textSecondary)
                            
                            Button {
                                withAnimation {
                                    showSuccessToast = false
                                }
                                onFinished?()   // ← langsung pop semua ke HomeView
                                
                            } label: {
                                Text("OK")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.bluePrimary)
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                            .padding(.top, 8)
                        }
                        .frame(width: geo.size.width * 0.5)
                        .padding(24)
                        .background(Color.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.15), radius: 10)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                }
            }
        }
    }
}

// MARK: - Export + Canvas Actions
extension CanvasView {
    
    /// Snapshot the current viewport size safely — called BEFORE any view transitions
    func snapshotViewportSize() -> CGSize {
        if let scrollView = canvasView.superview?.superview as? UIScrollView,
           scrollView.bounds.size != .zero {
            return scrollView.bounds.size
        }
        return UIScreen.main.bounds.size
    }
    
    func exportPoseImage() {
        guard !export.isExporting else { return } // debounce
        export.isExporting = true
        
        // Snapshot everything BEFORE going async
        let drawing = canvasView.drawing
        let currentViewport = snapshotViewportSize()
        let rotation = imageRotationDegrees
        let name = poseTitle.isEmpty ? savedPoseTitle : poseTitle
        let baseImage = image
        
        let frame = ExportManager.computeImageFrame(
            sourceImageSize: baseImage.size,
            viewportSize: currentViewport,
            rotationDegrees: rotation
        )
        
        Task.detached(priority: .userInitiated) {
            let result = await ExportManager.exportImage(
                baseImage: baseImage,
                drawing: drawing,
                imageFrame: frame,
                rotationDegrees: rotation,
                preferredName: name
            )
            await MainActor.run {
                export.exportedImage = result
                export.isExporting = false
                export.showShareSheet = result != nil
            }
        }
    }
    
    func rotateCanvas(by deltaDegrees: Double) {
        let currentViewport = snapshotViewportSize()
        let nextRotation = CanvasGeometry.normalizedRotationDegrees(
            imageRotationDegrees + deltaDegrees
        )
        let transform = CanvasGeometry.drawingRotationTransform(
            sourceImageSize: image.size,
            viewportSize: currentViewport,
            fromRotationDegrees: imageRotationDegrees,
            toRotationDegrees: nextRotation
        )
        canvasView.drawing = canvasView.drawing.transformed(using: transform)
        imageRotationDegrees = nextRotation
    }
    
    func savePose() {
        // Snapshot everything BEFORE going async
        let drawing = canvasView.drawing
        let currentViewport = snapshotViewportSize()
        let rotation = imageRotationDegrees
        let baseImage = image
        let title = poseTitle
        let refImage = originalImage  // Capture reference image
        
        guard let category = selectedCategory else { return }
        
        // Dismiss sheet immediately so user isn't waiting
        showSaveSheet = false
        isSaving = true
        
        let frame = ExportManager.computeImageFrame(
            sourceImageSize: baseImage.size,
            viewportSize: currentViewport,
            rotationDegrees: rotation
        )
        
        // Save image file to documents (can be done synchronously since it's fast for JPEG)
        guard let filename = saveImageToLocal(image: baseImage) else { return }
        
        let drawingData = drawing.dataRepresentation()
        
        // Encode reference image to JPEG off main thread too
        let referenceImageData = refImage?.jpegData(compressionQuality: 0.85)
        
        // Render thumbnail in background, save to SwiftData on main
        Task.detached(priority: .userInitiated) {
            let thumbData = ExportManager.generateThumbnail(
                baseImage: baseImage,
                drawing: drawing,
                imageFrame: frame,
                rotationDegrees: rotation
            )
            
            await MainActor.run {
                let newPose = PoseItem(
                    title: title,
                    imageName: filename,
                    category: category,
                    drawingData: drawingData,
                    referenceImageData: referenceImageData,
                    imageRotationDegrees: rotation
                )
                newPose.categoryNameBackup = category.name
                newPose.thumbnailData = thumbData
                
                modelContext.insert(newPose)
                do {
                    try modelContext.save()
                    savedPoseTitle = title
                    savedCategoryName = category.name
                    withAnimation { showSuccessToast = true }
                    poseTitle = ""
                } catch {
                    print("Gagal save ke SwiftData:", error)
                }
                isSaving = false
            }
        }
    }
}
