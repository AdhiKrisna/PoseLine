import Foundation
import SwiftData

@Model
final class Category {
    // ID unik yang tidak akan berubah meski nama kategori diganti
    @Attribute(.unique) var id: UUID
    var name: String
    
    @Relationship(deleteRule: .nullify, inverse: \PoseItem.category)
    var poses: [PoseItem]?
    
    init(name: String) {
        self.id = UUID()
        self.name = name
        self.poses = []
    }
}
