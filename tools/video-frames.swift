// Extract frames from a simulator .mov for Figma motion evidence.
//
// Usage:
//   swift tools/video-frames.swift <video> <out-directory> <start> <end> <step>
//
// Times are seconds. Frames are written as 000.png, 001.png, ... plus a
// manifest.txt with each frame's timestamp.
import AppKit
import AVFoundation
import Foundation

let args = CommandLine.arguments
guard args.count == 6,
      let start = Double(args[3]),
      let end = Double(args[4]),
      let step = Double(args[5]), step > 0 else {
  FileHandle.standardError.write(Data("usage: video-frames <video> <out> <start> <end> <step>\n".utf8))
  exit(2)
}

let videoURL = URL(fileURLWithPath: args[1])
let outputURL = URL(fileURLWithPath: args[2], isDirectory: true)
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

let asset = AVURLAsset(url: videoURL)
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero

var manifest = ""
var index = 0
var time = start
while time <= end + 0.0001 {
  let cmTime = CMTime(seconds: time, preferredTimescale: 600)
  do {
    let image = try generator.copyCGImage(at: cmTime, actualTime: nil)
    let bitmap = NSBitmapImageRep(cgImage: image)
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
      throw NSError(domain: "video-frames", code: 1)
    }
    let name = String(format: "%03d.png", index)
    try data.write(to: outputURL.appendingPathComponent(name))
    manifest += String(format: "%.3f %@\n", time, name)
  } catch {
    FileHandle.standardError.write(Data("frame \(time): \(error)\n".utf8))
  }
  index += 1
  time += step
}
try manifest.write(to: outputURL.appendingPathComponent("manifest.txt"), atomically: true, encoding: .utf8)
print("wrote \(index) frames to \(outputURL.path)")
