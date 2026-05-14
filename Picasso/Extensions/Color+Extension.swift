import SwiftUI

extension Color {
    
    // MARK: — Background
    static let background = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1) // #141A24
        : UIColor(red: 0.94, green: 0.97, blue: 1.00, alpha: 1) // #F0F7FF
    })
    
    static let surface = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 1) // #1F242E
        : UIColor.white                                        // #FFFFFF
    })
    
    // MARK: — Blue System
    static let bluePrimary = Color(red: 0.30, green: 0.64, blue: 1.00) // #4DA3FF
    
    static let blueLight = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.20, green: 0.40, blue: 0.70, alpha: 1) // #3366B3
        : UIColor(red: 0.65, green: 0.82, blue: 1.00, alpha: 1) // #A6D1FF
    })
    
    static let blueSoft = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.30, green: 0.64, blue: 1.00, alpha: 0.25) // #4DA3FF40
        : UIColor(red: 0.30, green: 0.64, blue: 1.00, alpha: 0.15) // #4DA3FF26
    })
    
    // MARK: — Text
    static let textPrimary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.92, green: 0.94, blue: 0.98, alpha: 1) // #EBF0FA
        : UIColor(red: 0.10, green: 0.15, blue: 0.25, alpha: 1) // #1A2640
    })
    
    static let textSecondary = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.65, green: 0.70, blue: 0.80, alpha: 1) // #A6B3CC
        : UIColor(red: 0.35, green: 0.45, blue: 0.60, alpha: 1) // #597399
    })
    
    static let textMuted = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor(red: 0.45, green: 0.50, blue: 0.60, alpha: 1) // #738099
        : UIColor(red: 0.55, green: 0.65, blue: 0.75, alpha: 1) // #8CA6BF
    })
    
    // MARK: — Border
    static let border = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
        ? UIColor.white.withAlphaComponent(0.08)                // #FFFFFF14
        : UIColor(red: 0.30, green: 0.64, blue: 1.00, alpha: 0.2) // #4DA3FF33
    })
}
