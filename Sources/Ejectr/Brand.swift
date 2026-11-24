import AppKit
import SwiftUI

/// Ejectr's identity: the eject mark on a sky-to-indigo tile.
enum Brand {
    static let sky = Color(red: 0.27, green: 0.69, blue: 1.00)     // #45B0FF
    static let indigo = Color(red: 0.33, green: 0.30, blue: 0.93)  // #544DED
    static let gradient = LinearGradient(colors: [sky, indigo], startPoint: .top, endPoint: .bottom)
}

/// The eject mark (a triangle over a bar), drawn in unit space so it stays crisp at any size.
struct Glyph: View {
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var triangle = Path()
            triangle.move(to: p(0.5, 0.16)); triangle.addLine(to: p(0.86, 0.58)); triangle.addLine(to: p(0.14, 0.58))
            triangle.closeSubpath()
            ctx.fill(triangle, with: .foreground)
            ctx.stroke(triangle, with: .foreground, style: StrokeStyle(lineWidth: 0.06 * s, lineJoin: .round))
            let bar = Path(roundedRect: CGRect(origin: p(0.14, 0.70), size: CGSize(width: 0.72 * s, height: 0.13 * s)),
                           cornerRadius: 0.04 * s, style: .continuous)
            ctx.fill(bar, with: .foreground)
        }
    }
}

/// The app icon: the glyph on the brand tile, laid out on Apple's 1024 pt icon grid (824 pt tile).
struct AppIconView: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.1855, style: .continuous)
                    .fill(Brand.gradient)
                    .overlay(
                        RoundedRectangle(cornerRadius: s * 0.1855, style: .continuous)
                            .fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center))
                    )
                    .shadow(color: .black.opacity(0.28), radius: s * 0.012, y: s * 0.01)
                Glyph()
                    .foregroundStyle(.white)
                    .frame(width: s * 0.46, height: s * 0.46)
                    .shadow(color: Brand.indigo.opacity(0.5), radius: s * 0.02, y: s * 0.01)
            }
            .frame(width: s * 0.805, height: s * 0.805)
            .frame(width: s, height: s)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// `Ejectr --render-art <dir>` writes the icon set and README art from the views above.
enum ArtRenderer {
    @MainActor static func run(_ dir: String) {
        let out = URL(fileURLWithPath: dir)
        let iconset = out.appendingPathComponent("AppIcon.iconset")
        try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
        for pt in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = scale == 1 ? "icon_\(pt)x\(pt).png" : "icon_\(pt)x\(pt)@2x.png"
                write(AppIconView().frame(width: CGFloat(pt), height: CGFloat(pt)), scale: CGFloat(scale), to: iconset.appendingPathComponent(name))
            }
        }
        write(AppIconView().frame(width: 512, height: 512), scale: 1, to: out.appendingPathComponent("logo.png"))
        write(Banner(width: 1280, height: 640), scale: 1, to: out.appendingPathComponent("social-preview.png"))
    }

    @MainActor private static func write(_ view: some View, scale: CGFloat, to url: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let cg = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            fatalError("could not render \(url.lastPathComponent)")
        }
        try! png.write(to: url)
    }
}

private struct Banner: View {
    let width: CGFloat, height: CGFloat

    var body: some View {
        HStack(spacing: height * 0.08) {
            AppIconView().frame(width: height * 0.62, height: height * 0.62)
            VStack(alignment: .leading, spacing: height * 0.03) {
                Text("Ejectr")
                    .font(.system(size: height * 0.21, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(white: 0.1))
                Text("“The disk wasn’t ejected…”\nNow you know who has it.")
                    .font(.system(size: height * 0.065, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(white: 0.35))
            }
        }
        .frame(width: width, height: height)
        .background(Color(white: 0.97))
    }
}
