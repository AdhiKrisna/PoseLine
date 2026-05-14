import SwiftUI
import PhotosUI
import SwiftData
@preconcurrency import Vision
let controlHeight: CGFloat = 64

// MARK: - CATEGORY BAR
extension HomeView {
    var categoryBar: some View {
        HStack(spacing: 10) {
            // Toggle Button
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: controlHeight * 0.65, height: controlHeight * 0.65)
                .background(isExpandedCategoryBar ? Color.bluePrimary : Color.clear)
                .clipShape(Circle())
                .onTapGesture {
                    withAnimation(.easeInOut) { isExpandedCategoryBar.toggle() }
                }
            
            if isExpandedCategoryBar { //cba scrollview pindah kesini
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        categoryItem("All", originalObject: nil)
                        
                        ForEach(categories) { category in
                            categoryItem(category.name, originalObject: category)
                        }
                        
                        Button {
                            showAddCategorySheet = true
                        } label: {
                            Image(systemName: "plus")
                                .frame(width: 36, height: 36)
                                .foregroundColor(.textPrimary)
                        }
                    }
                    .frame(height: controlHeight)
                    
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
                
            }
        }
        .padding(.horizontal, 10)
        .frame(height: controlHeight)
        .background(!isExpandedCategoryBar ? Color.bluePrimary : Color.white)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.border, lineWidth: 1))
        .fixedSize(horizontal: true, vertical: false)
        
    }
    
    // Update fungsi item agar menerima objek Category untuk penghapusan
    func categoryItem(_ title: String, originalObject: Category?) -> some View {
        Text(title)
            .font(.system(size: 16, weight: .semibold))
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(selectedCategory == title ? Color.bluePrimary.opacity(0.15) : Color.clear)
            .foregroundColor(selectedCategory == title ? Color.bluePrimary : Color.textPrimary)
            .clipShape(Capsule())
            .onTapGesture { selectedCategory = title }
            .contextMenu {
                if let category = originalObject, title != "Default Sketch" {
                    Button(role: .destructive) {
                        deleteCategory(category)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
    }
}

// MARK: Add Category Sheet
extension HomeView {
    var addCategorySheet: some View {
        NavigationStack {
            ZStack {
                Color.background
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack{
                            Text("New Category")
                                .font(.title2)
                                .fontWeight(.semibold)
                                .foregroundColor(.textPrimary)
                            Spacer()
                            Button(action: {
                                guard !newCategoryName.isEmpty else { return }
                                
                                // Panggil fungsi SwiftData
                                addCategory(name: newCategoryName)
                                
                                newCategoryName = ""
                                showAddCategorySheet = false
                            })
                            {
                                
                                Text("Save Category")
                                    .fontWeight(.medium)
                                    .padding(.horizontal, 16)
                                    .frame(height: 40)
                                    .background(
                                        newCategoryName.isEmpty
                                        ? Color.blueLight.opacity(0.4)
                                        : Color.bluePrimary
                                    )
                                    .foregroundColor(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .disabled(newCategoryName.isEmpty)
                        }
                        Text("Create a new pose category to organize your sketches.")
                            .font(.subheadline)
                            .foregroundColor(.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    TextField("e.g. Standing", text: $newCategoryName)
                        .textFieldStyle(.roundedBorder)
                        .padding(.vertical, 4)
                }
                .padding(24)
            }
        }
        .presentationDetents([.fraction(0.35)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - SWIFTDATA & LOGIC
extension HomeView {
    
    func setupInitialData() {
        let defaultName = "Default Sketch"
        
        // Cek apakah kategori default sudah ada
        let fetchDescriptor = FetchDescriptor<Category>(
            predicate: #Predicate { $0.name == defaultName }
        )
        
        do {
            let existing = try modelContext.fetch(fetchDescriptor)
            if existing.isEmpty {
                let defaultCat = Category(name: defaultName)
                modelContext.insert(defaultCat)
                try? modelContext.save()
            }
        } catch {
            print("Error checking initial data: \(error)")
        }
        
        if selectedCategory == nil {
            selectedCategory = "All"
        }
    }
    
    // tmbah Kategori Baru
    func addCategory(name: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }
        
        let newCat = Category(name: cleanName)
        modelContext.insert(newCat)
        try? modelContext.save()
        selectedCategory = cleanName
    }
    
    // Hapus Kategori
    func deleteCategory(_ category: Category) {
        // Jika kategori yang dihapus sedang dipilih, kembalikan filter ke "All"
        if selectedCategory == category.name {
            selectedCategory = "All"
        }
        
        withAnimation {
            modelContext.delete(category)
        }
    }
    func loadImageFromLocal(_ fileName: String) -> UIImage? {
        // Cek jika ini adalah image dari Assets (untuk dummy data)
        if let assetImage = UIImage(named: fileName) {
            return assetImage
        }
        
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        if let path = paths.first?.appendingPathComponent(fileName) {
            return UIImage(contentsOfFile: path.path)
        }
        
        return nil
    }
}

// MARK: - FAB
extension HomeView {
    var addPoseFAB: some View {
        ZStack(alignment: .trailing) {
            if showAddFAB {
                VStack(spacing: 12) {
                    Button {
                        showImagePicker = true
                        showAddFAB = false
                    } label: {
                        miniButton(icon: "photo", label: "Gallery")
                    }
                    .offset(x: -12)
                    
                    // Button Camera
                    Button {
                        goToCamera = true
                        showAddFAB = false
                    } label: {
                        miniButton(icon: "camera", label: "Camera")
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .padding(.trailing, controlHeight + 12)
            }
            
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    showAddFAB.toggle()
                }
            } label: {
                Image(systemName: showAddFAB ? "xmark" : "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: controlHeight, height: controlHeight)
                    .background(Color.bluePrimary)
                    .clipShape(Circle())
            }
        }
    }
}

// MARK: - MINI BUTTON
extension HomeView {
    
    func miniButton(icon: String, label: String) -> some View {
        HStack(spacing: 10) {
            
            Text(label)
                .font(.system(size: 14))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            
            Image(systemName: icon)
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(Color.bluePrimary)
                .clipShape(Circle())
        }
    }
}

//MARK: - GRID
extension HomeView{
    
    var poseLibraryGrid: some View {
        LazyVGrid(columns: columns) {
            ForEach(filteredItems) { item in
                NavigationLink(destination: DetailView(item: item)) {
                    poseCard(item)
                        .contentShape(Rectangle()) // ← full area tappable
                }
                .buttonStyle(PlainButtonStyle())
                .contextMenu {               // ← pindah ke sini, keluar dari poseCard
                    Button {
                        itemToEdit = item
                        showEditSheet = true
                    } label: {
                        Label("Edit Pose", systemImage: "pencil")
                    }
                    
                    Button(role: .destructive) {
                        itemToDelete = item
                        showDeletePoseDialog = true
                    } label: {
                        Label("Delete Pose", systemImage: "trash")
                    }
                }
            }
        }
    }

    func handlePhotoSelection() {
        Task {
            guard let item = selectedItem,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { return }
            
            selectedItem = nil
            selectedImage = image
            poseOutlineImage = nil
            showPreview = true
            isProcessingGallery = true
            
            // Full body+face+hand detection using PoseOutlineRenderer.transform
            PoseOutlineRenderer.transform(image: image) { outlineImage in
                guard self.showPreview, self.selectedImage != nil else {
                    self.isProcessingGallery = false
                    return
                }
                self.poseOutlineImage = outlineImage
                self.isProcessingGallery = false
            }
        }
    }
}

// MARK: - CARD
extension HomeView {
    
    @ViewBuilder
    func poseCard(_ item: PoseItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Area Gambar
            ZStack {
                if let thumbData = item.thumbnailData, let uiImage = UIImage(data: thumbData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .scaleEffect(1.16)
                } else if let baseImage = loadImageFromLocal(item.imageName) {
                    Image(uiImage: baseImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .scaleEffect(1.16)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 250)
            .clipped()
            
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.headline)
                    .foregroundColor(.textPrimary)
                    .lineLimit(1)
                Text(item.category?.name ?? item.categoryNameBackup) // Jika kategori dihapus, muncul ini
                    .font(.system(size: 12))
                    .foregroundColor(.textSecondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
        }
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(Color.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 3)
    }
    
    var updateSheet: some View {
        VStack(spacing: 0) {
            updateSheetHeader
            Divider()
            updateSheetForm
        }
        .background(Color.background)
    }
    
    // headernya update sheet
    private var updateSheetHeader: some View {
        HStack {
            Button { showEditSheet = false } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .padding(8)
                    .background(Color.blueSoft)
                    .foregroundColor(.bluePrimary)
                    .clipShape(Circle())
            }
            
            Spacer()
            
            Text("Update Pose")
                .font(.headline)
                .foregroundColor(.textPrimary)
            
            Spacer()
            
            Button(action: { updatePose() }) {
                Text("Save Changes")
                    .fontWeight(.medium)
                    .padding(.horizontal, 20)
                    .frame(height: 36)
                    .background(isPoseTitleEmpty ? Color.blueLight.opacity(0.4) : Color.bluePrimary)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(isPoseTitleEmpty)
        }
        .padding()
    }
    
    // --- SUB-VIEW 2: FORM CONTENT ---
    private var updateSheetForm: some View {
        VStack(spacing: 24) {
            // Informasi text
            VStack(alignment: .leading, spacing: 8) {
                Text("Edit Details")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.textPrimary)
                
                Text("Update your pose name and category below.")
                    .font(.caption)
                    .foregroundColor(.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            // Input Fields
            VStack(spacing: 16) {
                TextField("e.g. Standing Pose", text: $poseTitle)
                    .textFieldStyle(.roundedBorder)
                
                categoryPickerMenu
            }
            
            Spacer()
        }
        .padding(24)
    }
    
    // --- SUB-VIEW 3: PICKER MENU ---
    private var categoryPickerMenu: some View {
        Menu {
            Picker("Select Category", selection: $selectedCategoryForEdit) {
                //                Text("No Category").tag(Optional<Category>.none)
                ForEach(categories) { cat in
                    Text(cat.name).tag(Optional(cat)) // Tag adalah objek Category
                }
            }
        } label: {
            HStack {
                Image(systemName: "folder").foregroundColor(.bluePrimary)
                // Tampilkan nama dari kategori yang dipilih
                Text(selectedCategoryForEdit?.name ?? "Select Category")
                    .foregroundColor(selectedCategoryForEdit == nil ? .textMuted : .textPrimary)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 14))
                    .foregroundColor(.textMuted)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.blueSoft.opacity(0.5)))
        }
    }
    
    // Helper untuk mengecek string kosong agar logika di view lebih sederhana
    private var isPoseTitleEmpty: Bool {
        poseTitle.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    //    update pose
    func updatePose() {
        // mastiin item yang mau diedit ada
        guard let item = itemToEdit else { return }
        
        // validasi judul tidak boleh kosong
        let cleanedTitle = poseTitle.trimmingCharacters(in: .whitespaces)
        guard !cleanedTitle.isEmpty else { return }
        
        
        item.title = cleanedTitle
        item.category = selectedCategoryForEdit
        
        showEditSheet = false
        itemToEdit = nil
    }
    
    //hapus pose
    func deletePoseItem(_ item: PoseItem) {
        withAnimation {
            modelContext.delete(item)
            try? modelContext.save()
        }
    }
}

//MARK: EMPTY STATE
extension HomeView {
    
    var emptyPoseCard: some View {
        VStack(spacing: 12) {
            
            // image library
            Image(systemName: "photo.on.rectangle")
            
                .font(.system(size: 42, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 72, height: 72)
                .padding(10)
                .background(Color.bluePrimary)
                .clipShape(Circle())
                .shadow(color: Color.bluePrimary.opacity(0.3), radius: 10, x: 0, y: 4)
            
            
            
            Text("Pose is still empty")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.textPrimary)
            
            Text("Add your sketch pose at (📷) button at the bottom center")
                .font(.system(size: 16))
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            
            
            Divider()
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            
            // secondary hint
            HStack(spacing: 12) {
                
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.bluePrimary)
                    .frame(width: 36, height: 36)
                    .background(Color.blueSoft)
                    .clipShape(Circle())
                
                Text("Tap button at the top left corner to add category")
                    .font(.system(size: 14))
                    .foregroundColor(.textSecondary)
                
                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 300)
        .padding(.horizontal)
        .background(Color.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(Color.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 50)
    }
}

// MARK: - Overlay Preview
extension HomeView {
    var previewOverlay: some View {
        ZStack {
            if showPreview {
                Color.black.ignoresSafeArea()
                
                ZStack {
                    // Show sketch result if ready, otherwise show original with loading
                    Group {
                        if let outline = poseOutlineImage {
                            Image(uiImage: outline)
                                .resizable()
                                .scaledToFit()
                        } else if let image = selectedImage {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                        }
                    }
                    .rotationEffect(.degrees(previewRotation))
                    .ignoresSafeArea()
                    
                    if isProcessingGallery {
                        LoadingOverlay(message: "Detecting pose", submessage: "This might take a few seconds...")
                    } else {
                        VStack {
                            Spacer()
                            HStack(spacing: 30) {
                              
                                
                                Button {
                                    previewRotation -= 90
                                } label: {
                                    Image(systemName: "rotate.left.fill")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(width: 60, height: 60)
                                        .background(Color.bluePrimary)
                                        .clipShape(Circle())
                                }
                                Button {
                                    previewRotation += 90
                                } label: {
                                    Image(systemName: "rotate.right.fill")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(width: 60, height: 60)
                                        .background(Color.bluePrimary)
                                        .clipShape(Circle())
                                }
                                Button {
                                    showPreview = false
                                    goToCanvas = true
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(width: 60, height: 60)
                                        .background(Color.green)
                                        .clipShape(Circle())
                                }
                                Button {
                                    showPreview = false
                                    selectedImage = nil
                                    poseOutlineImage = nil
                                    isProcessingGallery = false
                                    previewRotation = 0
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(width: 60, height: 60)
                                        .background(Color.red)
                                        .clipShape(Circle())
                                }
                               
                            }
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
        }
    }
}
