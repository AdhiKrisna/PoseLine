import SwiftData
import SwiftUI

@Model
class PoseItem {
    @Attribute(.externalStorage) var thumbnailData: Data?
    var title: String
    var imageName: String
    var category: Category?
    var categoryNameBackup: String
    var drawingData: Data? // TAMBAHKAN INI (Gunakan Data agar kompatibel dengan PencilKit)
    @Attribute(.externalStorage) var referenceImageData: Data? // TAMBAHKAN INI (Untuk preview image asli)
    var imageRotationDegrees: Double

    init(
        title: String,
        imageName: String,
        category: Category? = nil,
        drawingData: Data? = nil,
        referenceImageData: Data? = nil,
        imageRotationDegrees: Double = 0
    ) {
        self.title = title
        self.imageName = imageName
        self.category = category
        self.categoryNameBackup = category?.name ?? "Uncategorized"
        self.drawingData = drawingData
        self.referenceImageData = referenceImageData
        self.imageRotationDegrees = imageRotationDegrees
    }
}
