// Joins each day and night picture into one wallpaper that follows the Mac's light and dark mode.
//
//     swift make-wallpapers.swift [folder of pictures] [folder to write to]
//
// Pictures are matched by name: tetons-day.jpg and tetons-night.jpg become tetons.heic.
import Foundation
import ImageIO

let args = CommandLine.arguments
let source = URL(fileURLWithPath: args.count > 1 ? args[1] : "wallpapers")
let target = URL(fileURLWithPath: args.count > 2 ? args[2] : "dynamic")
let space = "http://ns.apple.com/namespace/1.0/" as CFString
let prefix = "apple_desktop" as CFString

func stop(_ words: String) -> Never {
    FileHandle.standardError.write(Data((words + "\n").utf8))
    exit(1)
}

func picture(_ url: URL) -> CGImage {
    guard let file = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(file, 0, nil) else { stop("Could not read \(url.path)") }
    return image
}

// The note macOS looks for: the first picture is for light mode, the second for dark.
func note() -> CGImageMetadata {
    let data = CGImageMetadataCreateMutable()
    guard let list = try? PropertyListSerialization.data(fromPropertyList: ["l": 0, "d": 1], format: .binary, options: 0),
          CGImageMetadataRegisterNamespaceForPrefix(data, space, prefix, nil),
          let tag = CGImageMetadataTagCreate(space, prefix, "apr" as CFString, .string, list.base64EncodedString() as CFString),
          CGImageMetadataSetTagWithPath(data, nil, "apple_desktop:apr" as CFString, tag) else { stop("Could not write the light and dark note") }
    return data
}

guard let files = try? FileManager.default.contentsOfDirectory(at: source, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) else { stop("No folder at \(source.path)") }
let days = files.filter { ["jpg", "jpeg", "png", "tif", "tiff"].contains($0.pathExtension.lowercased()) && $0.deletingPathExtension().lastPathComponent.hasSuffix("-day") }.sorted { $0.path < $1.path }
if days.isEmpty { stop("No pictures ending in -day in \(source.path)") }
do { try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true) } catch { stop("Could not make the folder \(target.path)") }

for day in days {
    let name = String(day.deletingPathExtension().lastPathComponent.dropLast(4))
    let night = source.appendingPathComponent(name + "-night").appendingPathExtension(day.pathExtension)
    let light = picture(day), dark = picture(night)   // both read before anything is written
    let out = target.appendingPathComponent(name + ".heic")
    guard let file = CGImageDestinationCreateWithURL(out as CFURL, "public.heic" as CFString, 2, nil) else { stop("This Mac cannot write HEIC pictures") }
    let quality = [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
    CGImageDestinationAddImageAndMetadata(file, light, note(), quality)
    CGImageDestinationAddImage(file, dark, quality)
    guard CGImageDestinationFinalize(file) else { stop("Could not write \(out.path)") }
    print(out.path)
}
