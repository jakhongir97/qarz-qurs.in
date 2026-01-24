
import SwiftUI

struct AppColors {
    // Use system colors for automatic dark/light mode support
    static let background = Color(UIColor.systemBackground)
    static let secondaryBackground = Color(UIColor.secondarySystemBackground)
    static let tertiaryBackground = Color(UIColor.tertiarySystemBackground)
    
    // Text
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    
    // Tint/Accent - Use system tint
    static let accent = Color.accentColor
    static let primary = Color.accentColor
    
    // Semantic colors
    static let error = Color.red
    static let success = Color.green
    static let warning = Color.orange
}
