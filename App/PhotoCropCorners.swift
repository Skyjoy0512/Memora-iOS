import SwiftUI

/// The four corner brackets just outside the crop area.
struct PhotoCropCorners: Shape {
  var cornerLength: CGFloat = 22
  var outward: CGFloat = 8

  func path(in rect: CGRect) -> Path {
    let area = rect.insetBy(dx: -outward, dy: -outward)
    let length = min(cornerLength, min(area.width, area.height) / 3)
    var path = Path()
    // Top leading
    path.move(to: CGPoint(x: area.minX, y: area.minY + length))
    path.addLine(to: CGPoint(x: area.minX, y: area.minY))
    path.addLine(to: CGPoint(x: area.minX + length, y: area.minY))
    // Top trailing
    path.move(to: CGPoint(x: area.maxX - length, y: area.minY))
    path.addLine(to: CGPoint(x: area.maxX, y: area.minY))
    path.addLine(to: CGPoint(x: area.maxX, y: area.minY + length))
    // Bottom trailing
    path.move(to: CGPoint(x: area.maxX, y: area.maxY - length))
    path.addLine(to: CGPoint(x: area.maxX, y: area.maxY))
    path.addLine(to: CGPoint(x: area.maxX - length, y: area.maxY))
    // Bottom leading
    path.move(to: CGPoint(x: area.minX + length, y: area.maxY))
    path.addLine(to: CGPoint(x: area.minX, y: area.maxY))
    path.addLine(to: CGPoint(x: area.minX, y: area.maxY - length))
    return path
  }
}
