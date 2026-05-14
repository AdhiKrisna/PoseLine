         
import SwiftUI
import SwiftData
@main
struct PicassoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // Daftarkan model agar bisa diakses di seluruh aplikasi
        .modelContainer(for: [Category.self, PoseItem.self])
    }
}
