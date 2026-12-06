#if DEBUG
import SwiftUI

/// 96-point contours and reviewed keyframes from Motion Atlas v1.5.
/// This is a gallery study; production does not run these scenes.
enum BrandMotionShape {
  case base, strip, folded
}

struct BrandMotionFrame {
  var x: CGFloat
  var y: CGFloat
  var s: CGFloat
  var shape: BrandMotionShape
  var a: CGFloat
}

struct BrandMotionKeyframe {
  var t: Double
  var frame: BrandMotionFrame
}

struct BrandMotionTrack {
  var piece: Int
  var start: BrandMotionFrame
  var end: BrandMotionFrame
  var delay: Double
  var finish: Double
  var keyframes: [BrandMotionKeyframe]
}

struct BrandMotionScene: Identifiable {
  var id: String
  var title: String
  var japan: String
  var detail: String
  var duration: Double
  var tracks: [BrandMotionTrack]
}

struct BrandMotionSamples {
  var base: [CGPoint]
  var strip: [CGPoint]
  var folded: [CGPoint]

  func points(for shape: BrandMotionShape) -> [CGPoint] {
    switch shape {
    case .base: base
    case .strip: strip
    case .folded: folded
    }
  }
}

enum BrandMotionData {
  static let colors: [Color] = [
    color(0x416DA5), color(0x668D67), color(0xD8AC45), color(0xC76B51),
  ]

  private static func color(_ hex: UInt32) -> Color {
    Color(red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255)
  }

  static let samples: [BrandMotionSamples] = [
    BrandMotionSamples(
      base: [
      CGPoint(x: -24.000, y: -10.000), CGPoint(x: -24.385, y: -11.616), CGPoint(x: -24.385, y: -13.273), CGPoint(x: -23.847, y: -14.837), CGPoint(x: -22.793, y: -16.114), CGPoint(x: -21.422, y: -17.050),
      CGPoint(x: -19.898, y: -17.714), CGPoint(x: -18.280, y: -18.020), CGPoint(x: -16.617, y: -18.066), CGPoint(x: -14.955, y: -18.112), CGPoint(x: -13.292, y: -18.159), CGPoint(x: -11.629, y: -18.205),
      CGPoint(x: -9.966, y: -18.251), CGPoint(x: -8.304, y: -18.297), CGPoint(x: -6.641, y: -18.343), CGPoint(x: -4.978, y: -18.389), CGPoint(x: -3.315, y: -18.436), CGPoint(x: -1.653, y: -18.482),
      CGPoint(x: 0.010, y: -18.528), CGPoint(x: 1.673, y: -18.574), CGPoint(x: 3.336, y: -18.620), CGPoint(x: 4.998, y: -18.667), CGPoint(x: 6.661, y: -18.713), CGPoint(x: 8.324, y: -18.759),
      CGPoint(x: 9.987, y: -18.805), CGPoint(x: 11.649, y: -18.851), CGPoint(x: 13.312, y: -18.898), CGPoint(x: 14.975, y: -18.944), CGPoint(x: 16.638, y: -18.990), CGPoint(x: 18.299, y: -18.942),
      CGPoint(x: 19.938, y: -18.665), CGPoint(x: 21.493, y: -18.086), CGPoint(x: 22.855, y: -17.140), CGPoint(x: 23.892, y: -15.847), CGPoint(x: 24.556, y: -14.326), CGPoint(x: 24.899, y: -12.700),
      CGPoint(x: 25.000, y: -11.041), CGPoint(x: 24.865, y: -9.383), CGPoint(x: 24.727, y: -7.726), CGPoint(x: 24.589, y: -6.068), CGPoint(x: 24.451, y: -4.410), CGPoint(x: 24.313, y: -2.753),
      CGPoint(x: 24.175, y: -1.095), CGPoint(x: 24.036, y: 0.563), CGPoint(x: 23.898, y: 2.220), CGPoint(x: 23.760, y: 3.878), CGPoint(x: 23.622, y: 5.536), CGPoint(x: 23.484, y: 7.193),
      CGPoint(x: 23.346, y: 8.851), CGPoint(x: 23.208, y: 10.508), CGPoint(x: 23.069, y: 12.166), CGPoint(x: 22.959, y: 13.825), CGPoint(x: 22.578, y: 15.439), CGPoint(x: 21.712, y: 16.849),
      CGPoint(x: 20.417, y: 17.881), CGPoint(x: 18.885, y: 18.520), CGPoint(x: 17.259, y: 18.860), CGPoint(x: 15.601, y: 18.991), CGPoint(x: 13.940, y: 18.938), CGPoint(x: 12.279, y: 18.840),
      CGPoint(x: 10.619, y: 18.742), CGPoint(x: 8.958, y: 18.645), CGPoint(x: 7.298, y: 18.547), CGPoint(x: 5.637, y: 18.449), CGPoint(x: 3.977, y: 18.352), CGPoint(x: 2.316, y: 18.254),
      CGPoint(x: 0.656, y: 18.156), CGPoint(x: -1.005, y: 18.059), CGPoint(x: -2.665, y: 17.961), CGPoint(x: -4.326, y: 17.863), CGPoint(x: -5.987, y: 17.765), CGPoint(x: -7.647, y: 17.668),
      CGPoint(x: -9.308, y: 17.570), CGPoint(x: -10.968, y: 17.472), CGPoint(x: -12.629, y: 17.375), CGPoint(x: -14.289, y: 17.277), CGPoint(x: -15.950, y: 17.179), CGPoint(x: -17.610, y: 17.082),
      CGPoint(x: -19.271, y: 16.996), CGPoint(x: -20.916, y: 16.778), CGPoint(x: -22.419, y: 16.088), CGPoint(x: -23.503, y: 14.845), CGPoint(x: -24.029, y: 13.274), CGPoint(x: -24.140, y: 11.617),
      CGPoint(x: -24.000, y: 9.961), CGPoint(x: -24.000, y: 8.297), CGPoint(x: -24.000, y: 6.634), CGPoint(x: -24.000, y: 4.971), CGPoint(x: -24.000, y: 3.307), CGPoint(x: -24.000, y: 1.644),
      CGPoint(x: -24.000, y: -0.020), CGPoint(x: -24.000, y: -1.683), CGPoint(x: -24.000, y: -3.346), CGPoint(x: -24.000, y: -5.010), CGPoint(x: -24.000, y: -6.673), CGPoint(x: -24.000, y: -8.337),
      ],
      strip: [
      CGPoint(x: -30.934, y: -8.542), CGPoint(x: -29.273, y: -8.873), CGPoint(x: -27.583, y: -8.993), CGPoint(x: -25.887, y: -9.000), CGPoint(x: -24.192, y: -9.000), CGPoint(x: -22.497, y: -9.000),
      CGPoint(x: -20.802, y: -9.000), CGPoint(x: -19.106, y: -9.000), CGPoint(x: -17.411, y: -9.000), CGPoint(x: -15.716, y: -9.000), CGPoint(x: -14.020, y: -9.000), CGPoint(x: -12.325, y: -9.000),
      CGPoint(x: -10.630, y: -9.000), CGPoint(x: -8.934, y: -9.000), CGPoint(x: -7.239, y: -9.000), CGPoint(x: -5.544, y: -9.000), CGPoint(x: -3.849, y: -9.000), CGPoint(x: -2.153, y: -9.000),
      CGPoint(x: -0.458, y: -9.000), CGPoint(x: 1.237, y: -9.000), CGPoint(x: 2.933, y: -9.000), CGPoint(x: 4.628, y: -9.000), CGPoint(x: 6.323, y: -9.000), CGPoint(x: 8.019, y: -9.000),
      CGPoint(x: 9.714, y: -9.000), CGPoint(x: 11.409, y: -9.000), CGPoint(x: 13.104, y: -9.000), CGPoint(x: 14.800, y: -9.000), CGPoint(x: 16.495, y: -9.000), CGPoint(x: 18.190, y: -9.000),
      CGPoint(x: 19.886, y: -9.000), CGPoint(x: 21.581, y: -9.000), CGPoint(x: 23.276, y: -9.000), CGPoint(x: 24.972, y: -9.000), CGPoint(x: 26.667, y: -9.000), CGPoint(x: 28.360, y: -8.937),
      CGPoint(x: 30.026, y: -8.635), CGPoint(x: 31.584, y: -7.979), CGPoint(x: 32.855, y: -6.872), CGPoint(x: 33.650, y: -5.384), CGPoint(x: 33.973, y: -3.724), CGPoint(x: 34.000, y: -2.029),
      CGPoint(x: 34.000, y: -0.334), CGPoint(x: 34.000, y: 1.361), CGPoint(x: 34.000, y: 3.057), CGPoint(x: 33.827, y: 4.740), CGPoint(x: 33.230, y: 6.320), CGPoint(x: 32.132, y: 7.598),
      CGPoint(x: 30.660, y: 8.426), CGPoint(x: 29.023, y: 8.853), CGPoint(x: 27.335, y: 8.996), CGPoint(x: 25.639, y: 9.000), CGPoint(x: 23.944, y: 9.000), CGPoint(x: 22.249, y: 9.000),
      CGPoint(x: 20.554, y: 9.000), CGPoint(x: 18.858, y: 9.000), CGPoint(x: 17.163, y: 9.000), CGPoint(x: 15.468, y: 9.000), CGPoint(x: 13.772, y: 9.000), CGPoint(x: 12.077, y: 9.000),
      CGPoint(x: 10.382, y: 9.000), CGPoint(x: 8.686, y: 9.000), CGPoint(x: 6.991, y: 9.000), CGPoint(x: 5.296, y: 9.000), CGPoint(x: 3.601, y: 9.000), CGPoint(x: 1.905, y: 9.000),
      CGPoint(x: 0.210, y: 9.000), CGPoint(x: -1.485, y: 9.000), CGPoint(x: -3.181, y: 9.000), CGPoint(x: -4.876, y: 9.000), CGPoint(x: -6.571, y: 9.000), CGPoint(x: -8.267, y: 9.000),
      CGPoint(x: -9.962, y: 9.000), CGPoint(x: -11.657, y: 9.000), CGPoint(x: -13.353, y: 9.000), CGPoint(x: -15.048, y: 9.000), CGPoint(x: -16.743, y: 9.000), CGPoint(x: -18.438, y: 9.000),
      CGPoint(x: -20.134, y: 9.000), CGPoint(x: -21.829, y: 9.000), CGPoint(x: -23.524, y: 9.000), CGPoint(x: -25.220, y: 9.000), CGPoint(x: -26.915, y: 9.000), CGPoint(x: -28.607, y: 8.910),
      CGPoint(x: -30.264, y: 8.564), CGPoint(x: -31.793, y: 7.846), CGPoint(x: -33.004, y: 6.673), CGPoint(x: -33.724, y: 5.147), CGPoint(x: -33.988, y: 3.476), CGPoint(x: -34.000, y: 1.781),
      CGPoint(x: -34.000, y: 0.086), CGPoint(x: -34.000, y: -1.609), CGPoint(x: -34.000, y: -3.305), CGPoint(x: -34.000, y: -5.000), CGPoint(x: -33.626, y: -6.636), CGPoint(x: -32.479, y: -7.860),
      ],
      folded: [
      CGPoint(x: -17.000, y: -7.833), CGPoint(x: -17.000, y: -9.125), CGPoint(x: -17.000, y: -10.416), CGPoint(x: -17.000, y: -11.708), CGPoint(x: -17.000, y: -13.000), CGPoint(x: -16.722, y: -14.249),
      CGPoint(x: -15.853, y: -15.185), CGPoint(x: -14.673, y: -15.697), CGPoint(x: -13.404, y: -15.931), CGPoint(x: -12.114, y: -16.000), CGPoint(x: -10.822, y: -16.000), CGPoint(x: -9.530, y: -16.000),
      CGPoint(x: -8.239, y: -16.000), CGPoint(x: -6.947, y: -16.000), CGPoint(x: -5.655, y: -16.000), CGPoint(x: -4.363, y: -16.000), CGPoint(x: -3.071, y: -16.000), CGPoint(x: -1.780, y: -16.000),
      CGPoint(x: -0.488, y: -16.000), CGPoint(x: 0.804, y: -16.000), CGPoint(x: 2.096, y: -16.000), CGPoint(x: 3.388, y: -16.000), CGPoint(x: 4.679, y: -16.000), CGPoint(x: 5.971, y: -16.000),
      CGPoint(x: 7.263, y: -16.000), CGPoint(x: 8.392, y: -15.608), CGPoint(x: 9.306, y: -14.694), CGPoint(x: 10.219, y: -13.781), CGPoint(x: 11.133, y: -12.867), CGPoint(x: 12.046, y: -11.954),
      CGPoint(x: 12.960, y: -11.040), CGPoint(x: 13.873, y: -10.127), CGPoint(x: 14.787, y: -9.213), CGPoint(x: 15.700, y: -8.300), CGPoint(x: 16.613, y: -7.387), CGPoint(x: 17.527, y: -6.473),
      CGPoint(x: 18.440, y: -5.560), CGPoint(x: 19.000, y: -4.500), CGPoint(x: 19.000, y: -3.208), CGPoint(x: 19.000, y: -1.916), CGPoint(x: 19.000, y: -0.624), CGPoint(x: 19.000, y: 0.668),
      CGPoint(x: 19.000, y: 1.959), CGPoint(x: 19.000, y: 3.251), CGPoint(x: 19.000, y: 4.543), CGPoint(x: 19.000, y: 5.835), CGPoint(x: 19.000, y: 7.127), CGPoint(x: 19.000, y: 8.418),
      CGPoint(x: 19.000, y: 9.710), CGPoint(x: 19.000, y: 11.002), CGPoint(x: 18.885, y: 12.287), CGPoint(x: 18.481, y: 13.509), CGPoint(x: 17.724, y: 14.549), CGPoint(x: 16.671, y: 15.289),
      CGPoint(x: 15.460, y: 15.731), CGPoint(x: 14.188, y: 15.945), CGPoint(x: 12.898, y: 16.000), CGPoint(x: 11.606, y: 16.000), CGPoint(x: 10.314, y: 16.000), CGPoint(x: 9.022, y: 16.000),
      CGPoint(x: 7.730, y: 16.000), CGPoint(x: 6.438, y: 16.000), CGPoint(x: 5.147, y: 16.000), CGPoint(x: 3.855, y: 16.000), CGPoint(x: 2.563, y: 16.000), CGPoint(x: 1.271, y: 16.000),
      CGPoint(x: -0.021, y: 16.000), CGPoint(x: -1.312, y: 16.000), CGPoint(x: -2.604, y: 16.000), CGPoint(x: -3.896, y: 16.000), CGPoint(x: -5.188, y: 16.000), CGPoint(x: -6.480, y: 16.000),
      CGPoint(x: -7.771, y: 16.000), CGPoint(x: -9.063, y: 16.000), CGPoint(x: -10.355, y: 16.000), CGPoint(x: -11.647, y: 16.000), CGPoint(x: -12.936, y: 15.942), CGPoint(x: -14.185, y: 15.626),
      CGPoint(x: -15.289, y: 14.966), CGPoint(x: -16.118, y: 13.982), CGPoint(x: -16.636, y: 12.802), CGPoint(x: -16.905, y: 11.540), CGPoint(x: -16.998, y: 10.253), CGPoint(x: -17.000, y: 8.961),
      CGPoint(x: -17.000, y: 7.669), CGPoint(x: -17.000, y: 6.377), CGPoint(x: -17.000, y: 5.085), CGPoint(x: -17.000, y: 3.794), CGPoint(x: -17.000, y: 2.502), CGPoint(x: -17.000, y: 1.210),
      CGPoint(x: -17.000, y: -0.082), CGPoint(x: -17.000, y: -1.374), CGPoint(x: -17.000, y: -2.665), CGPoint(x: -17.000, y: -3.957), CGPoint(x: -17.000, y: -5.249), CGPoint(x: -17.000, y: -6.541),
      ],
    ),
    BrandMotionSamples(
      base: [
      CGPoint(x: -18.000, y: -16.000), CGPoint(x: -17.187, y: -17.043), CGPoint(x: -16.276, y: -18.001), CGPoint(x: -15.253, y: -18.837), CGPoint(x: -14.110, y: -19.499), CGPoint(x: -12.861, y: -19.929),
      CGPoint(x: -11.550, y: -20.083), CGPoint(x: -10.235, y: -19.964), CGPoint(x: -8.961, y: -19.611), CGPoint(x: -7.751, y: -19.079), CGPoint(x: -6.608, y: -18.414), CGPoint(x: -5.508, y: -17.679),
      CGPoint(x: -4.400, y: -16.957), CGPoint(x: -3.293, y: -16.234), CGPoint(x: -2.185, y: -15.512), CGPoint(x: -1.077, y: -14.789), CGPoint(x: 0.031, y: -14.066), CGPoint(x: 1.139, y: -13.344),
      CGPoint(x: 2.247, y: -12.621), CGPoint(x: 3.355, y: -11.899), CGPoint(x: 4.463, y: -11.176), CGPoint(x: 5.571, y: -10.454), CGPoint(x: 6.679, y: -9.731), CGPoint(x: 7.787, y: -9.008),
      CGPoint(x: 8.895, y: -8.286), CGPoint(x: 10.003, y: -7.563), CGPoint(x: 11.111, y: -6.841), CGPoint(x: 12.219, y: -6.118), CGPoint(x: 13.327, y: -5.395), CGPoint(x: 14.435, y: -4.673),
      CGPoint(x: 15.543, y: -3.950), CGPoint(x: 16.651, y: -3.228), CGPoint(x: 17.555, y: -2.285), CGPoint(x: 18.267, y: -1.170), CGPoint(x: 18.835, y: 0.023), CGPoint(x: 19.237, y: 1.282),
      CGPoint(x: 19.456, y: 2.586), CGPoint(x: 19.492, y: 3.907), CGPoint(x: 19.354, y: 5.221), CGPoint(x: 19.064, y: 6.511), CGPoint(x: 18.645, y: 7.765), CGPoint(x: 18.119, y: 8.979),
      CGPoint(x: 17.506, y: 10.151), CGPoint(x: 16.746, y: 11.217), CGPoint(x: 15.742, y: 12.078), CGPoint(x: 14.738, y: 12.939), CGPoint(x: 13.733, y: 13.800), CGPoint(x: 12.729, y: 14.661),
      CGPoint(x: 11.725, y: 15.522), CGPoint(x: 10.720, y: 16.383), CGPoint(x: 9.626, y: 17.000), CGPoint(x: 8.303, y: 17.000), CGPoint(x: 6.981, y: 17.000), CGPoint(x: 5.658, y: 17.000),
      CGPoint(x: 4.335, y: 17.000), CGPoint(x: 3.012, y: 17.000), CGPoint(x: 1.689, y: 17.000), CGPoint(x: 0.367, y: 17.000), CGPoint(x: -0.956, y: 17.000), CGPoint(x: -2.279, y: 17.000),
      CGPoint(x: -3.602, y: 17.000), CGPoint(x: -4.924, y: 17.000), CGPoint(x: -6.247, y: 17.000), CGPoint(x: -7.570, y: 17.000), CGPoint(x: -8.893, y: 17.000), CGPoint(x: -10.215, y: 17.000),
      CGPoint(x: -11.538, y: 17.000), CGPoint(x: -12.861, y: 17.000), CGPoint(x: -14.184, y: 17.000), CGPoint(x: -15.506, y: 17.000), CGPoint(x: -16.829, y: 17.000), CGPoint(x: -17.963, y: 16.372),
      CGPoint(x: -18.854, y: 15.400), CGPoint(x: -19.486, y: 14.241), CGPoint(x: -19.888, y: 12.983), CGPoint(x: -20.110, y: 11.679), CGPoint(x: -20.195, y: 10.360), CGPoint(x: -20.178, y: 9.037),
      CGPoint(x: -20.081, y: 7.718), CGPoint(x: -19.948, y: 6.402), CGPoint(x: -19.833, y: 5.085), CGPoint(x: -19.719, y: 3.767), CGPoint(x: -19.604, y: 2.449), CGPoint(x: -19.490, y: 1.131),
      CGPoint(x: -19.375, y: -0.187), CGPoint(x: -19.260, y: -1.504), CGPoint(x: -19.146, y: -2.822), CGPoint(x: -19.031, y: -4.140), CGPoint(x: -18.917, y: -5.458), CGPoint(x: -18.802, y: -6.775),
      CGPoint(x: -18.688, y: -8.093), CGPoint(x: -18.573, y: -9.411), CGPoint(x: -18.458, y: -10.729), CGPoint(x: -18.344, y: -12.047), CGPoint(x: -18.229, y: -13.364), CGPoint(x: -18.115, y: -14.682),
      ],
      strip: [
      CGPoint(x: -20.802, y: -9.000), CGPoint(x: -19.106, y: -9.000), CGPoint(x: -17.411, y: -9.000), CGPoint(x: -15.716, y: -9.000), CGPoint(x: -14.020, y: -9.000), CGPoint(x: -12.325, y: -9.000),
      CGPoint(x: -10.630, y: -9.000), CGPoint(x: -8.934, y: -9.000), CGPoint(x: -7.239, y: -9.000), CGPoint(x: -5.544, y: -9.000), CGPoint(x: -3.849, y: -9.000), CGPoint(x: -2.153, y: -9.000),
      CGPoint(x: -0.458, y: -9.000), CGPoint(x: 1.237, y: -9.000), CGPoint(x: 2.933, y: -9.000), CGPoint(x: 4.628, y: -9.000), CGPoint(x: 6.323, y: -9.000), CGPoint(x: 8.019, y: -9.000),
      CGPoint(x: 9.714, y: -9.000), CGPoint(x: 11.409, y: -9.000), CGPoint(x: 13.104, y: -9.000), CGPoint(x: 14.800, y: -9.000), CGPoint(x: 16.495, y: -9.000), CGPoint(x: 18.190, y: -9.000),
      CGPoint(x: 19.886, y: -9.000), CGPoint(x: 21.581, y: -9.000), CGPoint(x: 23.276, y: -9.000), CGPoint(x: 24.972, y: -9.000), CGPoint(x: 26.667, y: -9.000), CGPoint(x: 28.360, y: -8.937),
      CGPoint(x: 30.026, y: -8.635), CGPoint(x: 31.584, y: -7.979), CGPoint(x: 32.855, y: -6.872), CGPoint(x: 33.650, y: -5.384), CGPoint(x: 33.973, y: -3.724), CGPoint(x: 34.000, y: -2.029),
      CGPoint(x: 34.000, y: -0.334), CGPoint(x: 34.000, y: 1.361), CGPoint(x: 34.000, y: 3.057), CGPoint(x: 33.827, y: 4.740), CGPoint(x: 33.230, y: 6.320), CGPoint(x: 32.132, y: 7.598),
      CGPoint(x: 30.660, y: 8.426), CGPoint(x: 29.023, y: 8.853), CGPoint(x: 27.335, y: 8.996), CGPoint(x: 25.639, y: 9.000), CGPoint(x: 23.944, y: 9.000), CGPoint(x: 22.249, y: 9.000),
      CGPoint(x: 20.554, y: 9.000), CGPoint(x: 18.858, y: 9.000), CGPoint(x: 17.163, y: 9.000), CGPoint(x: 15.468, y: 9.000), CGPoint(x: 13.772, y: 9.000), CGPoint(x: 12.077, y: 9.000),
      CGPoint(x: 10.382, y: 9.000), CGPoint(x: 8.686, y: 9.000), CGPoint(x: 6.991, y: 9.000), CGPoint(x: 5.296, y: 9.000), CGPoint(x: 3.601, y: 9.000), CGPoint(x: 1.905, y: 9.000),
      CGPoint(x: 0.210, y: 9.000), CGPoint(x: -1.485, y: 9.000), CGPoint(x: -3.181, y: 9.000), CGPoint(x: -4.876, y: 9.000), CGPoint(x: -6.571, y: 9.000), CGPoint(x: -8.267, y: 9.000),
      CGPoint(x: -9.962, y: 9.000), CGPoint(x: -11.657, y: 9.000), CGPoint(x: -13.353, y: 9.000), CGPoint(x: -15.048, y: 9.000), CGPoint(x: -16.743, y: 9.000), CGPoint(x: -18.438, y: 9.000),
      CGPoint(x: -20.134, y: 9.000), CGPoint(x: -21.829, y: 9.000), CGPoint(x: -23.524, y: 9.000), CGPoint(x: -25.220, y: 9.000), CGPoint(x: -26.915, y: 9.000), CGPoint(x: -28.607, y: 8.910),
      CGPoint(x: -30.264, y: 8.564), CGPoint(x: -31.793, y: 7.846), CGPoint(x: -33.004, y: 6.673), CGPoint(x: -33.724, y: 5.147), CGPoint(x: -33.988, y: 3.476), CGPoint(x: -34.000, y: 1.781),
      CGPoint(x: -34.000, y: 0.086), CGPoint(x: -34.000, y: -1.609), CGPoint(x: -34.000, y: -3.305), CGPoint(x: -34.000, y: -5.000), CGPoint(x: -33.626, y: -6.636), CGPoint(x: -32.479, y: -7.860),
      CGPoint(x: -30.934, y: -8.542), CGPoint(x: -29.273, y: -8.873), CGPoint(x: -27.583, y: -8.993), CGPoint(x: -25.887, y: -9.000), CGPoint(x: -24.192, y: -9.000), CGPoint(x: -22.497, y: -9.000),
      ],
      folded: [
      CGPoint(x: -15.853, y: -15.185), CGPoint(x: -14.673, y: -15.697), CGPoint(x: -13.404, y: -15.931), CGPoint(x: -12.114, y: -16.000), CGPoint(x: -10.822, y: -16.000), CGPoint(x: -9.530, y: -16.000),
      CGPoint(x: -8.239, y: -16.000), CGPoint(x: -6.947, y: -16.000), CGPoint(x: -5.655, y: -16.000), CGPoint(x: -4.363, y: -16.000), CGPoint(x: -3.071, y: -16.000), CGPoint(x: -1.780, y: -16.000),
      CGPoint(x: -0.488, y: -16.000), CGPoint(x: 0.804, y: -16.000), CGPoint(x: 2.096, y: -16.000), CGPoint(x: 3.388, y: -16.000), CGPoint(x: 4.679, y: -16.000), CGPoint(x: 5.971, y: -16.000),
      CGPoint(x: 7.263, y: -16.000), CGPoint(x: 8.392, y: -15.608), CGPoint(x: 9.306, y: -14.694), CGPoint(x: 10.219, y: -13.781), CGPoint(x: 11.133, y: -12.867), CGPoint(x: 12.046, y: -11.954),
      CGPoint(x: 12.960, y: -11.040), CGPoint(x: 13.873, y: -10.127), CGPoint(x: 14.787, y: -9.213), CGPoint(x: 15.700, y: -8.300), CGPoint(x: 16.613, y: -7.387), CGPoint(x: 17.527, y: -6.473),
      CGPoint(x: 18.440, y: -5.560), CGPoint(x: 19.000, y: -4.500), CGPoint(x: 19.000, y: -3.208), CGPoint(x: 19.000, y: -1.916), CGPoint(x: 19.000, y: -0.624), CGPoint(x: 19.000, y: 0.668),
      CGPoint(x: 19.000, y: 1.959), CGPoint(x: 19.000, y: 3.251), CGPoint(x: 19.000, y: 4.543), CGPoint(x: 19.000, y: 5.835), CGPoint(x: 19.000, y: 7.127), CGPoint(x: 19.000, y: 8.418),
      CGPoint(x: 19.000, y: 9.710), CGPoint(x: 19.000, y: 11.002), CGPoint(x: 18.885, y: 12.287), CGPoint(x: 18.481, y: 13.509), CGPoint(x: 17.724, y: 14.549), CGPoint(x: 16.671, y: 15.289),
      CGPoint(x: 15.460, y: 15.731), CGPoint(x: 14.188, y: 15.945), CGPoint(x: 12.898, y: 16.000), CGPoint(x: 11.606, y: 16.000), CGPoint(x: 10.314, y: 16.000), CGPoint(x: 9.022, y: 16.000),
      CGPoint(x: 7.730, y: 16.000), CGPoint(x: 6.438, y: 16.000), CGPoint(x: 5.147, y: 16.000), CGPoint(x: 3.855, y: 16.000), CGPoint(x: 2.563, y: 16.000), CGPoint(x: 1.271, y: 16.000),
      CGPoint(x: -0.021, y: 16.000), CGPoint(x: -1.312, y: 16.000), CGPoint(x: -2.604, y: 16.000), CGPoint(x: -3.896, y: 16.000), CGPoint(x: -5.188, y: 16.000), CGPoint(x: -6.480, y: 16.000),
      CGPoint(x: -7.771, y: 16.000), CGPoint(x: -9.063, y: 16.000), CGPoint(x: -10.355, y: 16.000), CGPoint(x: -11.647, y: 16.000), CGPoint(x: -12.936, y: 15.942), CGPoint(x: -14.185, y: 15.626),
      CGPoint(x: -15.289, y: 14.966), CGPoint(x: -16.118, y: 13.982), CGPoint(x: -16.636, y: 12.802), CGPoint(x: -16.905, y: 11.540), CGPoint(x: -16.998, y: 10.253), CGPoint(x: -17.000, y: 8.961),
      CGPoint(x: -17.000, y: 7.669), CGPoint(x: -17.000, y: 6.377), CGPoint(x: -17.000, y: 5.085), CGPoint(x: -17.000, y: 3.794), CGPoint(x: -17.000, y: 2.502), CGPoint(x: -17.000, y: 1.210),
      CGPoint(x: -17.000, y: -0.082), CGPoint(x: -17.000, y: -1.374), CGPoint(x: -17.000, y: -2.665), CGPoint(x: -17.000, y: -3.957), CGPoint(x: -17.000, y: -5.249), CGPoint(x: -17.000, y: -6.541),
      CGPoint(x: -17.000, y: -7.833), CGPoint(x: -17.000, y: -9.125), CGPoint(x: -17.000, y: -10.416), CGPoint(x: -17.000, y: -11.708), CGPoint(x: -17.000, y: -13.000), CGPoint(x: -16.722, y: -14.249),
      ],
    ),
    BrandMotionSamples(
      base: [
      CGPoint(x: -19.000, y: 22.000), CGPoint(x: -20.366, y: 21.304), CGPoint(x: -21.597, y: 20.393), CGPoint(x: -22.590, y: 19.230), CGPoint(x: -23.225, y: 17.839), CGPoint(x: -23.452, y: 16.326),
      CGPoint(x: -23.332, y: 14.799), CGPoint(x: -22.960, y: 13.312), CGPoint(x: -22.413, y: 11.880), CGPoint(x: -21.742, y: 10.501), CGPoint(x: -21.039, y: 9.137), CGPoint(x: -20.335, y: 7.774),
      CGPoint(x: -19.631, y: 6.411), CGPoint(x: -18.928, y: 5.048), CGPoint(x: -18.224, y: 3.685), CGPoint(x: -17.521, y: 2.321), CGPoint(x: -16.817, y: 0.958), CGPoint(x: -16.113, y: -0.405),
      CGPoint(x: -15.410, y: -1.768), CGPoint(x: -14.706, y: -3.132), CGPoint(x: -14.003, y: -4.495), CGPoint(x: -13.299, y: -5.858), CGPoint(x: -12.595, y: -7.221), CGPoint(x: -11.892, y: -8.584),
      CGPoint(x: -11.188, y: -9.948), CGPoint(x: -10.485, y: -11.311), CGPoint(x: -9.781, y: -12.674), CGPoint(x: -9.077, y: -14.037), CGPoint(x: -8.374, y: -15.401), CGPoint(x: -7.670, y: -16.764),
      CGPoint(x: -6.967, y: -18.127), CGPoint(x: -6.263, y: -19.490), CGPoint(x: -5.495, y: -20.817), CGPoint(x: -4.543, y: -22.017), CGPoint(x: -3.354, y: -22.979), CGPoint(x: -1.914, y: -23.476),
      CGPoint(x: -0.397, y: -23.337), CGPoint(x: 0.996, y: -22.705), CGPoint(x: 2.231, y: -21.797), CGPoint(x: 3.338, y: -20.736), CGPoint(x: 4.267, y: -19.526), CGPoint(x: 5.019, y: -18.189),
      CGPoint(x: 5.771, y: -16.852), CGPoint(x: 6.523, y: -15.515), CGPoint(x: 7.275, y: -14.178), CGPoint(x: 8.027, y: -12.841), CGPoint(x: 8.779, y: -11.504), CGPoint(x: 9.531, y: -10.167),
      CGPoint(x: 10.283, y: -8.829), CGPoint(x: 11.036, y: -7.492), CGPoint(x: 11.788, y: -6.155), CGPoint(x: 12.540, y: -4.818), CGPoint(x: 13.292, y: -3.481), CGPoint(x: 14.044, y: -2.144),
      CGPoint(x: 14.796, y: -0.807), CGPoint(x: 15.548, y: 0.530), CGPoint(x: 16.300, y: 1.867), CGPoint(x: 17.052, y: 3.204), CGPoint(x: 17.804, y: 4.541), CGPoint(x: 18.557, y: 5.878),
      CGPoint(x: 19.309, y: 7.215), CGPoint(x: 20.061, y: 8.553), CGPoint(x: 20.813, y: 9.890), CGPoint(x: 21.565, y: 11.227), CGPoint(x: 22.278, y: 12.584), CGPoint(x: 22.831, y: 14.014),
      CGPoint(x: 23.173, y: 15.507), CGPoint(x: 23.188, y: 17.037), CGPoint(x: 22.750, y: 18.500), CGPoint(x: 21.847, y: 19.731), CGPoint(x: 20.631, y: 20.659), CGPoint(x: 19.252, y: 21.328),
      CGPoint(x: 17.794, y: 21.805), CGPoint(x: 16.284, y: 22.000), CGPoint(x: 14.750, y: 22.000), CGPoint(x: 13.216, y: 22.000), CGPoint(x: 11.682, y: 22.000), CGPoint(x: 10.148, y: 22.000),
      CGPoint(x: 8.614, y: 22.000), CGPoint(x: 7.079, y: 22.000), CGPoint(x: 5.545, y: 22.000), CGPoint(x: 4.011, y: 22.000), CGPoint(x: 2.477, y: 22.000), CGPoint(x: 0.943, y: 22.000),
      CGPoint(x: -0.591, y: 22.000), CGPoint(x: -2.125, y: 22.000), CGPoint(x: -3.659, y: 22.000), CGPoint(x: -5.193, y: 22.000), CGPoint(x: -6.727, y: 22.000), CGPoint(x: -8.261, y: 22.000),
      CGPoint(x: -9.795, y: 22.000), CGPoint(x: -11.330, y: 22.000), CGPoint(x: -12.864, y: 22.000), CGPoint(x: -14.398, y: 22.000), CGPoint(x: -15.932, y: 22.000), CGPoint(x: -17.466, y: 22.000),
      ],
      strip: [
      CGPoint(x: -20.134, y: 9.000), CGPoint(x: -21.829, y: 9.000), CGPoint(x: -23.524, y: 9.000), CGPoint(x: -25.220, y: 9.000), CGPoint(x: -26.915, y: 9.000), CGPoint(x: -28.607, y: 8.910),
      CGPoint(x: -30.264, y: 8.564), CGPoint(x: -31.793, y: 7.846), CGPoint(x: -33.004, y: 6.673), CGPoint(x: -33.724, y: 5.147), CGPoint(x: -33.988, y: 3.476), CGPoint(x: -34.000, y: 1.781),
      CGPoint(x: -34.000, y: 0.086), CGPoint(x: -34.000, y: -1.609), CGPoint(x: -34.000, y: -3.305), CGPoint(x: -34.000, y: -5.000), CGPoint(x: -33.626, y: -6.636), CGPoint(x: -32.479, y: -7.860),
      CGPoint(x: -30.934, y: -8.542), CGPoint(x: -29.273, y: -8.873), CGPoint(x: -27.583, y: -8.993), CGPoint(x: -25.887, y: -9.000), CGPoint(x: -24.192, y: -9.000), CGPoint(x: -22.497, y: -9.000),
      CGPoint(x: -20.802, y: -9.000), CGPoint(x: -19.106, y: -9.000), CGPoint(x: -17.411, y: -9.000), CGPoint(x: -15.716, y: -9.000), CGPoint(x: -14.020, y: -9.000), CGPoint(x: -12.325, y: -9.000),
      CGPoint(x: -10.630, y: -9.000), CGPoint(x: -8.934, y: -9.000), CGPoint(x: -7.239, y: -9.000), CGPoint(x: -5.544, y: -9.000), CGPoint(x: -3.849, y: -9.000), CGPoint(x: -2.153, y: -9.000),
      CGPoint(x: -0.458, y: -9.000), CGPoint(x: 1.237, y: -9.000), CGPoint(x: 2.933, y: -9.000), CGPoint(x: 4.628, y: -9.000), CGPoint(x: 6.323, y: -9.000), CGPoint(x: 8.019, y: -9.000),
      CGPoint(x: 9.714, y: -9.000), CGPoint(x: 11.409, y: -9.000), CGPoint(x: 13.104, y: -9.000), CGPoint(x: 14.800, y: -9.000), CGPoint(x: 16.495, y: -9.000), CGPoint(x: 18.190, y: -9.000),
      CGPoint(x: 19.886, y: -9.000), CGPoint(x: 21.581, y: -9.000), CGPoint(x: 23.276, y: -9.000), CGPoint(x: 24.972, y: -9.000), CGPoint(x: 26.667, y: -9.000), CGPoint(x: 28.360, y: -8.937),
      CGPoint(x: 30.026, y: -8.635), CGPoint(x: 31.584, y: -7.979), CGPoint(x: 32.855, y: -6.872), CGPoint(x: 33.650, y: -5.384), CGPoint(x: 33.973, y: -3.724), CGPoint(x: 34.000, y: -2.029),
      CGPoint(x: 34.000, y: -0.334), CGPoint(x: 34.000, y: 1.361), CGPoint(x: 34.000, y: 3.057), CGPoint(x: 33.827, y: 4.740), CGPoint(x: 33.230, y: 6.320), CGPoint(x: 32.132, y: 7.598),
      CGPoint(x: 30.660, y: 8.426), CGPoint(x: 29.023, y: 8.853), CGPoint(x: 27.335, y: 8.996), CGPoint(x: 25.639, y: 9.000), CGPoint(x: 23.944, y: 9.000), CGPoint(x: 22.249, y: 9.000),
      CGPoint(x: 20.554, y: 9.000), CGPoint(x: 18.858, y: 9.000), CGPoint(x: 17.163, y: 9.000), CGPoint(x: 15.468, y: 9.000), CGPoint(x: 13.772, y: 9.000), CGPoint(x: 12.077, y: 9.000),
      CGPoint(x: 10.382, y: 9.000), CGPoint(x: 8.686, y: 9.000), CGPoint(x: 6.991, y: 9.000), CGPoint(x: 5.296, y: 9.000), CGPoint(x: 3.601, y: 9.000), CGPoint(x: 1.905, y: 9.000),
      CGPoint(x: 0.210, y: 9.000), CGPoint(x: -1.485, y: 9.000), CGPoint(x: -3.181, y: 9.000), CGPoint(x: -4.876, y: 9.000), CGPoint(x: -6.571, y: 9.000), CGPoint(x: -8.267, y: 9.000),
      CGPoint(x: -9.962, y: 9.000), CGPoint(x: -11.657, y: 9.000), CGPoint(x: -13.353, y: 9.000), CGPoint(x: -15.048, y: 9.000), CGPoint(x: -16.743, y: 9.000), CGPoint(x: -18.438, y: 9.000),
      ],
      folded: [
      CGPoint(x: -15.289, y: 14.966), CGPoint(x: -16.118, y: 13.982), CGPoint(x: -16.636, y: 12.802), CGPoint(x: -16.905, y: 11.540), CGPoint(x: -16.998, y: 10.253), CGPoint(x: -17.000, y: 8.961),
      CGPoint(x: -17.000, y: 7.669), CGPoint(x: -17.000, y: 6.377), CGPoint(x: -17.000, y: 5.085), CGPoint(x: -17.000, y: 3.794), CGPoint(x: -17.000, y: 2.502), CGPoint(x: -17.000, y: 1.210),
      CGPoint(x: -17.000, y: -0.082), CGPoint(x: -17.000, y: -1.374), CGPoint(x: -17.000, y: -2.665), CGPoint(x: -17.000, y: -3.957), CGPoint(x: -17.000, y: -5.249), CGPoint(x: -17.000, y: -6.541),
      CGPoint(x: -17.000, y: -7.833), CGPoint(x: -17.000, y: -9.125), CGPoint(x: -17.000, y: -10.416), CGPoint(x: -17.000, y: -11.708), CGPoint(x: -17.000, y: -13.000), CGPoint(x: -16.722, y: -14.249),
      CGPoint(x: -15.853, y: -15.185), CGPoint(x: -14.673, y: -15.697), CGPoint(x: -13.404, y: -15.931), CGPoint(x: -12.114, y: -16.000), CGPoint(x: -10.822, y: -16.000), CGPoint(x: -9.530, y: -16.000),
      CGPoint(x: -8.239, y: -16.000), CGPoint(x: -6.947, y: -16.000), CGPoint(x: -5.655, y: -16.000), CGPoint(x: -4.363, y: -16.000), CGPoint(x: -3.071, y: -16.000), CGPoint(x: -1.780, y: -16.000),
      CGPoint(x: -0.488, y: -16.000), CGPoint(x: 0.804, y: -16.000), CGPoint(x: 2.096, y: -16.000), CGPoint(x: 3.388, y: -16.000), CGPoint(x: 4.679, y: -16.000), CGPoint(x: 5.971, y: -16.000),
      CGPoint(x: 7.263, y: -16.000), CGPoint(x: 8.392, y: -15.608), CGPoint(x: 9.306, y: -14.694), CGPoint(x: 10.219, y: -13.781), CGPoint(x: 11.133, y: -12.867), CGPoint(x: 12.046, y: -11.954),
      CGPoint(x: 12.960, y: -11.040), CGPoint(x: 13.873, y: -10.127), CGPoint(x: 14.787, y: -9.213), CGPoint(x: 15.700, y: -8.300), CGPoint(x: 16.613, y: -7.387), CGPoint(x: 17.527, y: -6.473),
      CGPoint(x: 18.440, y: -5.560), CGPoint(x: 19.000, y: -4.500), CGPoint(x: 19.000, y: -3.208), CGPoint(x: 19.000, y: -1.916), CGPoint(x: 19.000, y: -0.624), CGPoint(x: 19.000, y: 0.668),
      CGPoint(x: 19.000, y: 1.959), CGPoint(x: 19.000, y: 3.251), CGPoint(x: 19.000, y: 4.543), CGPoint(x: 19.000, y: 5.835), CGPoint(x: 19.000, y: 7.127), CGPoint(x: 19.000, y: 8.418),
      CGPoint(x: 19.000, y: 9.710), CGPoint(x: 19.000, y: 11.002), CGPoint(x: 18.885, y: 12.287), CGPoint(x: 18.481, y: 13.509), CGPoint(x: 17.724, y: 14.549), CGPoint(x: 16.671, y: 15.289),
      CGPoint(x: 15.460, y: 15.731), CGPoint(x: 14.188, y: 15.945), CGPoint(x: 12.898, y: 16.000), CGPoint(x: 11.606, y: 16.000), CGPoint(x: 10.314, y: 16.000), CGPoint(x: 9.022, y: 16.000),
      CGPoint(x: 7.730, y: 16.000), CGPoint(x: 6.438, y: 16.000), CGPoint(x: 5.147, y: 16.000), CGPoint(x: 3.855, y: 16.000), CGPoint(x: 2.563, y: 16.000), CGPoint(x: 1.271, y: 16.000),
      CGPoint(x: -0.021, y: 16.000), CGPoint(x: -1.312, y: 16.000), CGPoint(x: -2.604, y: 16.000), CGPoint(x: -3.896, y: 16.000), CGPoint(x: -5.188, y: 16.000), CGPoint(x: -6.480, y: 16.000),
      CGPoint(x: -7.771, y: 16.000), CGPoint(x: -9.063, y: 16.000), CGPoint(x: -10.355, y: 16.000), CGPoint(x: -11.647, y: 16.000), CGPoint(x: -12.936, y: 15.942), CGPoint(x: -14.185, y: 15.626),
      ],
    ),
    BrandMotionSamples(
      base: [
      CGPoint(x: -8.000, y: 15.000), CGPoint(x: -9.016, y: 14.490), CGPoint(x: -9.990, y: 13.902), CGPoint(x: -10.913, y: 13.238), CGPoint(x: -11.778, y: 12.500), CGPoint(x: -12.580, y: 11.694),
      CGPoint(x: -13.315, y: 10.826), CGPoint(x: -13.978, y: 9.902), CGPoint(x: -14.568, y: 8.930), CGPoint(x: -15.083, y: 7.917), CGPoint(x: -15.524, y: 6.868), CGPoint(x: -15.892, y: 5.792),
      CGPoint(x: -16.186, y: 4.694), CGPoint(x: -16.410, y: 3.579), CGPoint(x: -16.564, y: 2.452), CGPoint(x: -16.649, y: 1.318), CGPoint(x: -16.668, y: 0.181), CGPoint(x: -16.620, y: -0.955),
      CGPoint(x: -16.507, y: -2.087), CGPoint(x: -16.329, y: -3.210), CGPoint(x: -16.087, y: -4.322), CGPoint(x: -15.780, y: -5.417), CGPoint(x: -15.409, y: -6.492), CGPoint(x: -14.973, y: -7.542),
      CGPoint(x: -14.472, y: -8.563), CGPoint(x: -13.905, y: -9.548), CGPoint(x: -13.272, y: -10.493), CGPoint(x: -12.573, y: -11.391), CGPoint(x: -11.810, y: -12.233), CGPoint(x: -10.983, y: -13.014),
      CGPoint(x: -10.091, y: -13.719), CGPoint(x: -9.163, y: -14.378), CGPoint(x: -8.202, y: -14.985), CGPoint(x: -7.207, y: -15.536), CGPoint(x: -6.181, y: -16.028), CGPoint(x: -5.128, y: -16.456),
      CGPoint(x: -4.049, y: -16.816), CGPoint(x: -2.949, y: -17.105), CGPoint(x: -1.833, y: -17.321), CGPoint(x: -0.704, y: -17.462), CGPoint(x: 0.431, y: -17.525), CGPoint(x: 1.568, y: -17.512),
      CGPoint(x: 2.702, y: -17.421), CGPoint(x: 3.827, y: -17.254), CGPoint(x: 4.938, y: -17.012), CGPoint(x: 6.030, y: -16.697), CGPoint(x: 7.100, y: -16.310), CGPoint(x: 8.142, y: -15.856),
      CGPoint(x: 9.153, y: -15.335), CGPoint(x: 10.129, y: -14.751), CGPoint(x: 11.066, y: -14.106), CGPoint(x: 11.961, y: -13.404), CGPoint(x: 12.809, y: -12.647), CGPoint(x: 13.608, y: -11.838),
      CGPoint(x: 14.355, y: -10.980), CGPoint(x: 15.045, y: -10.076), CGPoint(x: 15.676, y: -9.130), CGPoint(x: 16.244, y: -8.144), CGPoint(x: 16.746, y: -7.124), CGPoint(x: 17.178, y: -6.072),
      CGPoint(x: 17.539, y: -4.994), CGPoint(x: 17.826, y: -3.893), CGPoint(x: 18.043, y: -2.777), CGPoint(x: 18.221, y: -1.654), CGPoint(x: 18.331, y: -0.522), CGPoint(x: 18.367, y: 0.615),
      CGPoint(x: 18.325, y: 1.751), CGPoint(x: 18.202, y: 2.882), CGPoint(x: 17.994, y: 4.000), CGPoint(x: 17.700, y: 5.098), CGPoint(x: 17.321, y: 6.170), CGPoint(x: 16.857, y: 7.209),
      CGPoint(x: 16.312, y: 8.207), CGPoint(x: 15.690, y: 9.159), CGPoint(x: 14.996, y: 10.060), CGPoint(x: 14.237, y: 10.906), CGPoint(x: 13.418, y: 11.695), CGPoint(x: 12.546, y: 12.425),
      CGPoint(x: 11.626, y: 13.094), CGPoint(x: 10.665, y: 13.702), CGPoint(x: 9.668, y: 14.249), CGPoint(x: 8.640, y: 14.736), CGPoint(x: 7.586, y: 15.161), CGPoint(x: 6.509, y: 15.527),
      CGPoint(x: 5.413, y: 15.833), CGPoint(x: 4.303, y: 16.080), CGPoint(x: 3.182, y: 16.269), CGPoint(x: 2.052, y: 16.399), CGPoint(x: 0.917, y: 16.471), CGPoint(x: -0.220, y: 16.486),
      CGPoint(x: -1.357, y: 16.444), CGPoint(x: -2.490, y: 16.345), CGPoint(x: -3.616, y: 16.188), CGPoint(x: -4.734, y: 15.975), CGPoint(x: -5.839, y: 15.706), CGPoint(x: -6.928, y: 15.381),
      ],
      strip: [
      CGPoint(x: -13.353, y: 9.000), CGPoint(x: -15.048, y: 9.000), CGPoint(x: -16.743, y: 9.000), CGPoint(x: -18.438, y: 9.000), CGPoint(x: -20.134, y: 9.000), CGPoint(x: -21.829, y: 9.000),
      CGPoint(x: -23.524, y: 9.000), CGPoint(x: -25.220, y: 9.000), CGPoint(x: -26.915, y: 9.000), CGPoint(x: -28.607, y: 8.910), CGPoint(x: -30.264, y: 8.564), CGPoint(x: -31.793, y: 7.846),
      CGPoint(x: -33.004, y: 6.673), CGPoint(x: -33.724, y: 5.147), CGPoint(x: -33.988, y: 3.476), CGPoint(x: -34.000, y: 1.781), CGPoint(x: -34.000, y: 0.086), CGPoint(x: -34.000, y: -1.609),
      CGPoint(x: -34.000, y: -3.305), CGPoint(x: -34.000, y: -5.000), CGPoint(x: -33.626, y: -6.636), CGPoint(x: -32.479, y: -7.860), CGPoint(x: -30.934, y: -8.542), CGPoint(x: -29.273, y: -8.873),
      CGPoint(x: -27.583, y: -8.993), CGPoint(x: -25.887, y: -9.000), CGPoint(x: -24.192, y: -9.000), CGPoint(x: -22.497, y: -9.000), CGPoint(x: -20.802, y: -9.000), CGPoint(x: -19.106, y: -9.000),
      CGPoint(x: -17.411, y: -9.000), CGPoint(x: -15.716, y: -9.000), CGPoint(x: -14.020, y: -9.000), CGPoint(x: -12.325, y: -9.000), CGPoint(x: -10.630, y: -9.000), CGPoint(x: -8.934, y: -9.000),
      CGPoint(x: -7.239, y: -9.000), CGPoint(x: -5.544, y: -9.000), CGPoint(x: -3.849, y: -9.000), CGPoint(x: -2.153, y: -9.000), CGPoint(x: -0.458, y: -9.000), CGPoint(x: 1.237, y: -9.000),
      CGPoint(x: 2.933, y: -9.000), CGPoint(x: 4.628, y: -9.000), CGPoint(x: 6.323, y: -9.000), CGPoint(x: 8.019, y: -9.000), CGPoint(x: 9.714, y: -9.000), CGPoint(x: 11.409, y: -9.000),
      CGPoint(x: 13.104, y: -9.000), CGPoint(x: 14.800, y: -9.000), CGPoint(x: 16.495, y: -9.000), CGPoint(x: 18.190, y: -9.000), CGPoint(x: 19.886, y: -9.000), CGPoint(x: 21.581, y: -9.000),
      CGPoint(x: 23.276, y: -9.000), CGPoint(x: 24.972, y: -9.000), CGPoint(x: 26.667, y: -9.000), CGPoint(x: 28.360, y: -8.937), CGPoint(x: 30.026, y: -8.635), CGPoint(x: 31.584, y: -7.979),
      CGPoint(x: 32.855, y: -6.872), CGPoint(x: 33.650, y: -5.384), CGPoint(x: 33.973, y: -3.724), CGPoint(x: 34.000, y: -2.029), CGPoint(x: 34.000, y: -0.334), CGPoint(x: 34.000, y: 1.361),
      CGPoint(x: 34.000, y: 3.057), CGPoint(x: 33.827, y: 4.740), CGPoint(x: 33.230, y: 6.320), CGPoint(x: 32.132, y: 7.598), CGPoint(x: 30.660, y: 8.426), CGPoint(x: 29.023, y: 8.853),
      CGPoint(x: 27.335, y: 8.996), CGPoint(x: 25.639, y: 9.000), CGPoint(x: 23.944, y: 9.000), CGPoint(x: 22.249, y: 9.000), CGPoint(x: 20.554, y: 9.000), CGPoint(x: 18.858, y: 9.000),
      CGPoint(x: 17.163, y: 9.000), CGPoint(x: 15.468, y: 9.000), CGPoint(x: 13.772, y: 9.000), CGPoint(x: 12.077, y: 9.000), CGPoint(x: 10.382, y: 9.000), CGPoint(x: 8.686, y: 9.000),
      CGPoint(x: 6.991, y: 9.000), CGPoint(x: 5.296, y: 9.000), CGPoint(x: 3.601, y: 9.000), CGPoint(x: 1.905, y: 9.000), CGPoint(x: 0.210, y: 9.000), CGPoint(x: -1.485, y: 9.000),
      CGPoint(x: -3.181, y: 9.000), CGPoint(x: -4.876, y: 9.000), CGPoint(x: -6.571, y: 9.000), CGPoint(x: -8.267, y: 9.000), CGPoint(x: -9.962, y: 9.000), CGPoint(x: -11.657, y: 9.000),
      ],
      folded: [
      CGPoint(x: -9.063, y: 16.000), CGPoint(x: -10.355, y: 16.000), CGPoint(x: -11.647, y: 16.000), CGPoint(x: -12.936, y: 15.942), CGPoint(x: -14.185, y: 15.626), CGPoint(x: -15.289, y: 14.966),
      CGPoint(x: -16.118, y: 13.982), CGPoint(x: -16.636, y: 12.802), CGPoint(x: -16.905, y: 11.540), CGPoint(x: -16.998, y: 10.253), CGPoint(x: -17.000, y: 8.961), CGPoint(x: -17.000, y: 7.669),
      CGPoint(x: -17.000, y: 6.377), CGPoint(x: -17.000, y: 5.085), CGPoint(x: -17.000, y: 3.794), CGPoint(x: -17.000, y: 2.502), CGPoint(x: -17.000, y: 1.210), CGPoint(x: -17.000, y: -0.082),
      CGPoint(x: -17.000, y: -1.374), CGPoint(x: -17.000, y: -2.665), CGPoint(x: -17.000, y: -3.957), CGPoint(x: -17.000, y: -5.249), CGPoint(x: -17.000, y: -6.541), CGPoint(x: -17.000, y: -7.833),
      CGPoint(x: -17.000, y: -9.125), CGPoint(x: -17.000, y: -10.416), CGPoint(x: -17.000, y: -11.708), CGPoint(x: -17.000, y: -13.000), CGPoint(x: -16.722, y: -14.249), CGPoint(x: -15.853, y: -15.185),
      CGPoint(x: -14.673, y: -15.697), CGPoint(x: -13.404, y: -15.931), CGPoint(x: -12.114, y: -16.000), CGPoint(x: -10.822, y: -16.000), CGPoint(x: -9.530, y: -16.000), CGPoint(x: -8.239, y: -16.000),
      CGPoint(x: -6.947, y: -16.000), CGPoint(x: -5.655, y: -16.000), CGPoint(x: -4.363, y: -16.000), CGPoint(x: -3.071, y: -16.000), CGPoint(x: -1.780, y: -16.000), CGPoint(x: -0.488, y: -16.000),
      CGPoint(x: 0.804, y: -16.000), CGPoint(x: 2.096, y: -16.000), CGPoint(x: 3.388, y: -16.000), CGPoint(x: 4.679, y: -16.000), CGPoint(x: 5.971, y: -16.000), CGPoint(x: 7.263, y: -16.000),
      CGPoint(x: 8.392, y: -15.608), CGPoint(x: 9.306, y: -14.694), CGPoint(x: 10.219, y: -13.781), CGPoint(x: 11.133, y: -12.867), CGPoint(x: 12.046, y: -11.954), CGPoint(x: 12.960, y: -11.040),
      CGPoint(x: 13.873, y: -10.127), CGPoint(x: 14.787, y: -9.213), CGPoint(x: 15.700, y: -8.300), CGPoint(x: 16.613, y: -7.387), CGPoint(x: 17.527, y: -6.473), CGPoint(x: 18.440, y: -5.560),
      CGPoint(x: 19.000, y: -4.500), CGPoint(x: 19.000, y: -3.208), CGPoint(x: 19.000, y: -1.916), CGPoint(x: 19.000, y: -0.624), CGPoint(x: 19.000, y: 0.668), CGPoint(x: 19.000, y: 1.959),
      CGPoint(x: 19.000, y: 3.251), CGPoint(x: 19.000, y: 4.543), CGPoint(x: 19.000, y: 5.835), CGPoint(x: 19.000, y: 7.127), CGPoint(x: 19.000, y: 8.418), CGPoint(x: 19.000, y: 9.710),
      CGPoint(x: 19.000, y: 11.002), CGPoint(x: 18.885, y: 12.287), CGPoint(x: 18.481, y: 13.509), CGPoint(x: 17.724, y: 14.549), CGPoint(x: 16.671, y: 15.289), CGPoint(x: 15.460, y: 15.731),
      CGPoint(x: 14.188, y: 15.945), CGPoint(x: 12.898, y: 16.000), CGPoint(x: 11.606, y: 16.000), CGPoint(x: 10.314, y: 16.000), CGPoint(x: 9.022, y: 16.000), CGPoint(x: 7.730, y: 16.000),
      CGPoint(x: 6.438, y: 16.000), CGPoint(x: 5.147, y: 16.000), CGPoint(x: 3.855, y: 16.000), CGPoint(x: 2.563, y: 16.000), CGPoint(x: 1.271, y: 16.000), CGPoint(x: -0.021, y: 16.000),
      CGPoint(x: -1.312, y: 16.000), CGPoint(x: -2.604, y: 16.000), CGPoint(x: -3.896, y: 16.000), CGPoint(x: -5.188, y: 16.000), CGPoint(x: -6.480, y: 16.000), CGPoint(x: -7.771, y: 16.000),
      ],
    ),
  ]

  static let scenes: [BrandMotionScene] = [
    BrandMotionScene(
      id: "assemble",
      title: "Assembly",
      japan: "記憶が加わる",
      detail: """
      既存の3片は静止。新しい断片だけが空席に収まる。保存が完了したことを表現する一回限りの動き。
      """,
      duration: 780,
      tracks: [
        BrandMotionTrack(
          piece: 0,
          start: BrandMotionFrame(x: 164.25, y: 156.8, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 164.25, y: 156.8, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 1,
          start: BrandMotionFrame(x: 243.45, y: 160.1, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 243.45, y: 160.1, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 2,
          start: BrandMotionFrame(x: 179.1, y: 79.25, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 179.1, y: 79.25, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 3,
          start: BrandMotionFrame(x: 343, y: 51, s: 0.8, shape: .folded, a: 1),
          end: BrandMotionFrame(x: 240.15, y: 87.5, s: 1.65, shape: .base, a: 1),
          delay: 0.04,
          finish: 0.95,
          keyframes: []
        ),
      ]
    ),
    BrandMotionScene(
      id: "retrieve",
      title: "Retrieval",
      japan: "記憶を取り出す",
      detail: """
      選ばれた2つの記録の複製だけが引用領域へ移る。元の4片は一切動かさない。実アプリではソース行の強調を優先。
      """,
      duration: 940,
      tracks: [
        BrandMotionTrack(
          piece: 0,
          start: BrandMotionFrame(x: 53.2, y: 152.76, s: 1.28, shape: .base, a: 1),
          end: BrandMotionFrame(x: 53.2, y: 152.76, s: 1.28, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 1,
          start: BrandMotionFrame(x: 114.64, y: 155.32, s: 1.28, shape: .base, a: 1),
          end: BrandMotionFrame(x: 114.64, y: 155.32, s: 1.28, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 2,
          start: BrandMotionFrame(x: 64.72, y: 92.6, s: 1.28, shape: .base, a: 1),
          end: BrandMotionFrame(x: 64.72, y: 92.6, s: 1.28, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 3,
          start: BrandMotionFrame(x: 112.08, y: 99, s: 1.28, shape: .base, a: 1),
          end: BrandMotionFrame(x: 112.08, y: 99, s: 1.28, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 0,
          start: BrandMotionFrame(x: 53.2, y: 152.76, s: 1.28, shape: .base, a: 0),
          end: BrandMotionFrame(x: 283, y: 80, s: 1.12, shape: .base, a: 1),
          delay: 0.08,
          finish: 0.84,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 2,
          start: BrandMotionFrame(x: 64.72, y: 92.6, s: 1.28, shape: .base, a: 0),
          end: BrandMotionFrame(x: 283, y: 153, s: 1.12, shape: .base, a: 1),
          delay: 0.18,
          finish: 0.94,
          keyframes: []
        ),
      ]
    ),
    BrandMotionScene(
      id: "synthesize",
      title: "Synthesis",
      japan: "知識が形になる",
      detail: """
      4本の情報片を、輪郭の連続変形によって正式シンボルへ統合する。実際のAI内部処理を示すものではない。
      """,
      duration: 1680,
      tracks: [
        BrandMotionTrack(
          piece: 0,
          start: BrandMotionFrame(x: 200, y: 145, s: 1.55, shape: .strip, a: 1),
          end: BrandMotionFrame(x: 164.25, y: 156.8, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: [
            BrandMotionKeyframe(t: 0, frame: BrandMotionFrame(x: 200, y: 145, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.28, frame: BrandMotionFrame(x: 96, y: 145, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.7, frame: BrandMotionFrame(x: 96, y: 156.8, s: 1.65, shape: .base, a: 1)),
            BrandMotionKeyframe(t: 1, frame: BrandMotionFrame(x: 164.25, y: 156.8, s: 1.65, shape: .base, a: 1)),
          ]
        ),
        BrandMotionTrack(
          piece: 1,
          start: BrandMotionFrame(x: 200, y: 192, s: 1.55, shape: .strip, a: 1),
          end: BrandMotionFrame(x: 243.45, y: 160.1, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: [
            BrandMotionKeyframe(t: 0, frame: BrandMotionFrame(x: 200, y: 192, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.28, frame: BrandMotionFrame(x: 304, y: 192, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.7, frame: BrandMotionFrame(x: 304, y: 160.1, s: 1.65, shape: .base, a: 1)),
            BrandMotionKeyframe(t: 1, frame: BrandMotionFrame(x: 243.45, y: 160.1, s: 1.65, shape: .base, a: 1)),
          ]
        ),
        BrandMotionTrack(
          piece: 2,
          start: BrandMotionFrame(x: 200, y: 42, s: 1.55, shape: .strip, a: 1),
          end: BrandMotionFrame(x: 179.1, y: 79.25, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: [
            BrandMotionKeyframe(t: 0, frame: BrandMotionFrame(x: 200, y: 42, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.28, frame: BrandMotionFrame(x: 96, y: 42, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.7, frame: BrandMotionFrame(x: 96, y: 79.25, s: 1.65, shape: .base, a: 1)),
            BrandMotionKeyframe(t: 1, frame: BrandMotionFrame(x: 179.1, y: 79.25, s: 1.65, shape: .base, a: 1)),
          ]
        ),
        BrandMotionTrack(
          piece: 3,
          start: BrandMotionFrame(x: 200, y: 91, s: 1.55, shape: .strip, a: 1),
          end: BrandMotionFrame(x: 240.15, y: 87.5, s: 1.65, shape: .base, a: 1),
          delay: 0,
          finish: 1,
          keyframes: [
            BrandMotionKeyframe(t: 0, frame: BrandMotionFrame(x: 200, y: 91, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.28, frame: BrandMotionFrame(x: 304, y: 91, s: 1.55, shape: .strip, a: 1)),
            BrandMotionKeyframe(t: 0.7, frame: BrandMotionFrame(x: 304, y: 87.5, s: 1.65, shape: .base, a: 1)),
            BrandMotionKeyframe(t: 1, frame: BrandMotionFrame(x: 240.15, y: 87.5, s: 1.65, shape: .base, a: 1)),
          ]
        ),
      ]
    ),
    BrandMotionScene(
      id: "reframe",
      title: "Recomposition",
      japan: "記憶の再構成",
      detail: """
      正式シンボルから非対称な編集的構図に変化する。ロゴの代替ではなく、ブランドアートとして使用する。
      """,
      duration: 1880,
      tracks: [
        BrandMotionTrack(
          piece: 0,
          start: BrandMotionFrame(x: 164.25, y: 156.8, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 71, y: 165, s: 2.65, shape: .base, a: 1),
          delay: 0,
          finish: 0.91,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 1,
          start: BrandMotionFrame(x: 243.45, y: 160.1, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 310, y: 178, s: 2.3, shape: .base, a: 1),
          delay: 0.1,
          finish: 1,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 2,
          start: BrandMotionFrame(x: 179.1, y: 79.25, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 100, y: 57, s: 1.75, shape: .base, a: 1),
          delay: 0.05,
          finish: 0.89,
          keyframes: []
        ),
        BrandMotionTrack(
          piece: 3,
          start: BrandMotionFrame(x: 240.15, y: 87.5, s: 1.65, shape: .base, a: 1),
          end: BrandMotionFrame(x: 277, y: 53, s: 2.25, shape: .base, a: 1),
          delay: 0.16,
          finish: 0.96,
          keyframes: []
        ),
      ]
    ),
  ]
}
#endif
