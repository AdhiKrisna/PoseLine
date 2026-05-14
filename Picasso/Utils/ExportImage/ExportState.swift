import SwiftUI
import UIKit

/// Reusable state untuk export + share sheet
struct ExportState {
    var exportedImage: UIImage? = nil
    var isExporting: Bool = false
    var showShareSheet: Bool = false
    
    mutating func reset() {
        exportedImage = nil
        isExporting = false
        showShareSheet = false
    }
}
