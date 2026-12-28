import SwiftUI

extension EnvironmentValues {
  /// True only while the Ask AI sunrise field is on screen, so overlaid
  /// secondary copy and unselected marks stay readable against its colour.
  @Entry var memoraAuroraActive = false
}

extension View {
  /// Picks primary ink while the aurora is behind this label.
  func memoraAuroraSecondary(_ active: Bool) -> Color {
    active ? MemoraPalette.textPrimary : MemoraPalette.textSecondary
  }
}
