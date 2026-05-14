import SwiftUI
import SwiftData
import PencilKit

// MARK: - Action Buttons
extension DetailView {
    
    var actionButtons: some View {
        HStack(spacing: 20) {
            rotateButton(
                systemImage: "rotate.left.fill",
                action: { rotateCanvas(by: -90) }
            )
            
            Button {
                showUpdateSheet = true
            } label: {
                Text("Update Pose")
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

// MARK: - Update Sheet (Penyesuaian Picker)
extension DetailView {
    var updateSheet: some View {
        VStack(spacing: 0) {
            // HEADER dengan Tombol Close (xmark)
            HStack {
                Button { showUpdateSheet = false } label: {
                    Image(systemName: "xmark")
                        .font(.title2).fontWeight(.bold)
                        .padding(8)
                        .background(Color.blueSoft)
                        .foregroundColor(.bluePrimary)
                        .clipShape(Circle())
                }
                
                Spacer()
                
                Text("Update Pose")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.textPrimary)
                
                Spacer()
                
                Button(action: {
                    updatePose()
                }) {
                    
                    Text("Save Changes")
                        .font(.title2)
                        .fontWeight(.medium)
                        .padding(.horizontal, 20)
                        .frame(height: 36)
                        .background(
                            poseTitle.trimmingCharacters(in: .whitespaces).isEmpty
                            ? Color.blueLight.opacity(0.4)
                            : Color.bluePrimary
                        )
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(poseTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
            
            Divider()
            
            VStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Edit Details")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.textPrimary)
                    
                    Text("Update your pose name and category below.")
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
                        
                        Picker("Select Category", selection: $selectedCategory) {
                            ForEach(categoriesList) { category in
                                Text(category.name).tag(Optional(category))
                            }
                        }
                    } label: {
                        categorySelectorLabel
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                Spacer()
            }
            .padding(24)
        }
        .background(Color.background)
    }
    
    func updatePose() {
        // Snapshot viewport size NOW (before any sheet dismiss / view transition)
        let currentViewport = snapshotViewportSize()
        let drawing = canvasView.drawing
        let rotation = imageRotationDegrees
        
        guard let baseImage = loadImageFromLocal(item.imageName) else { return }
        
        // Update text fields immediately (fast)
        item.title = poseTitle
        item.category = selectedCategory
        item.drawingData = drawing.dataRepresentation()
        item.imageRotationDegrees = rotation
        
        // Dismiss sheet immediately so user isn't waiting
        showUpdateSheet = false
        isSaving = true
        
        // Render thumbnail in background
        Task.detached(priority: .userInitiated) {
            let frame = ExportManager.computeImageFrame(
                sourceImageSize: baseImage.size,
                viewportSize: currentViewport,
                rotationDegrees: rotation
            )
            let thumbData = ExportManager.generateThumbnail(
                baseImage: baseImage,
                drawing: drawing,
                imageFrame: frame,
                rotationDegrees: rotation
            )
            
            await MainActor.run {
                item.thumbnailData = thumbData
                try? modelContext.save()
                
                savedPoseTitle = poseTitle
                savedCategoryName = selectedCategory?.name ?? "No Category"
                withAnimation { showSuccessToast = true }
                isSaving = false
            }
        }
    }
}

// MARK: - Add Category baru di Update Sheet
extension DetailView {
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

// MARK: - Logic & Category Management
extension DetailView {
    var addCategorySheet: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("New Category")
                        .font(.title2).fontWeight(.semibold)
                        .foregroundColor(.textPrimary)
                    Spacer()
                    Button(action: addNewCategory) {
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
                Text("Create a new pose category.")
                    .font(.subheadline).foregroundColor(.textSecondary)
            }
            
            TextField("e.g. Action", text: $newCategoryName)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)
            
            Spacer()
        }
        .padding(24)
        .background(Color.background.ignoresSafeArea())
        .presentationDetents([.fraction(0.35)])
        .presentationDragIndicator(.visible)
    }
    
    func addNewCategory() {
        let trimmedName = newCategoryName.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return }
        
        if let existing = categoriesList.first(where: { $0.name.lowercased() == trimmedName.lowercased() }) {
            selectedCategory = existing
        } else {
            let newCat = Category(name: trimmedName)
            modelContext.insert(newCat)
            selectedCategory = newCat
        }
        
        newCategoryName = ""
        showAddCategoryAlert = false
    }
}


//MARK: Sucess pop up
extension DetailView {
    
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
                            
                            Text("Your Pose Updated Successfully")
                                .font(.headline)
                                .foregroundColor(.textPrimary)
                            
                            Text("Your new pose name: \(savedPoseTitle) has been updated to \(savedCategoryName) successfully")
                                .font(.subheadline)
                                .foregroundColor(.textSecondary)
                            
                            Button {
                                withAnimation {
                                    showSuccessToast = false
                                }
                                dismiss()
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

extension DetailView {
    /// Snapshot the current viewport size safely — called BEFORE any view transitions
    func snapshotViewportSize() -> CGSize {
        if let scrollView = canvasView.superview?.superview as? UIScrollView,
           scrollView.bounds.size != .zero {
            return scrollView.bounds.size
        }
        return UIScreen.main.bounds.size
    }
    
    func loadDrawing() {
        guard
            let data = item.drawingData,
            let drawing = try? PKDrawing(data: data)
        else { return }
        canvasView.drawing = drawing
    }
    
    func saveDrawingChanges() {
        item.drawingData = canvasView.drawing.dataRepresentation()
        item.imageRotationDegrees = imageRotationDegrees
        try? modelContext.save()
    }
    
    func exportPoseImage() {
        guard !export.isExporting else { return } // debounce
        guard let baseImage = loadImageFromLocal(item.imageName) else { return }
        export.isExporting = true
        
        // Snapshot everything BEFORE going async
        let drawing = canvasView.drawing
        let currentViewport = snapshotViewportSize()
        let rotation = imageRotationDegrees
        let name = item.title
        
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
        guard let baseImage = loadImageFromLocal(item.imageName) else { return }
        let currentViewport = snapshotViewportSize()
        let nextRotation = CanvasGeometry.normalizedRotationDegrees(
            imageRotationDegrees + deltaDegrees
        )
        let transform = CanvasGeometry.drawingRotationTransform(
            sourceImageSize: baseImage.size,
            viewportSize: currentViewport,
            fromRotationDegrees: imageRotationDegrees,
            toRotationDegrees: nextRotation
        )
        canvasView.drawing = canvasView.drawing.transformed(using: transform)
        imageRotationDegrees = nextRotation
    }
}
