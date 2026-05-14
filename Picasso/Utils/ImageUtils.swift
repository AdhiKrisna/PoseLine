import SwiftUI
import Foundation
import UIKit
import PencilKit

func saveImageToLocal(image: UIImage) -> String? {
    let filename = UUID().uuidString + ".jpg"
    
    let url = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(filename)
    
    // Use JPEG instead of PNG — reduces file size from ~30MB to ~2MB for 12MP photos
    guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
    
    do {
        try data.write(to: url)
        print(" Saved at:", url)
        return filename
    } catch {
        print(" Failed to save image:", error)
        return nil
    }
}

func loadImageFromLocal(_ filename: String) -> UIImage? {
    let url = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(filename)
    
    return UIImage(contentsOfFile: url.path)
}
