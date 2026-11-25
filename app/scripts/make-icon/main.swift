// Renders Snuffler through snuffler.metal onto a rounded tile and writes Resources/AppIcon.icns.
// Not part of the app. Run from anywhere: app/scripts/make-icon/run.sh
import AppKit
import Metal

let args = CommandLine.arguments
let metalSource = try! String(contentsOfFile: args[1], encoding: .utf8)
let outPNG = URL(fileURLWithPath: args[2])

let device = MTLCreateSystemDefaultDevice()!
let renderer = try! SnufflerRenderer(device: device, source: metalSource)

// Render big, at the page's aspect ratio, then scale down onto the tile.
let w = 1620, h = 1572
var u = SnufflerUniforms()
u.uRes = SIMD2<Float>(Float(w), Float(h))
let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
let tex = device.makeTexture(descriptor: d)!
renderer.draw(u, to: tex, shadow: true, waitUntilDone: true)
var px = [UInt8](repeating: 0, count: w * h * 4)
tex.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let snuffler: CGImage = px.withUnsafeMutableBytes { buf in
    let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    return ctx.makeImage()!
}

// Crop to what he actually covers, so he fills the tile.
func opaqueBounds(_ px: [UInt8], _ w: Int, _ h: Int) -> CGRect {
    var minX = w, minY = h, maxX = 0, maxY = 0
    for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 24 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    } }
    return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
}
let crop = snuffler.cropping(to: opaqueBounds(px, w, h))!

// macOS icon grid: 1024 canvas, 824 tile with ~185 corner radius, 100 margin.
let S = 1024
let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let path = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
ctx.addPath(path); ctx.setFillColor(CGColor(srgbRed: 0.20, green: 0.22, blue: 0.27, alpha: 1)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(path); ctx.clip()
let grad = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 0.33, green: 0.47, blue: 0.62, alpha: 1),
                                                   CGColor(srgbRed: 0.13, green: 0.16, blue: 0.22, alpha: 1)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
// Fit him inside the tile, hanging from its top edge.
let inset = tile.insetBy(dx: 50, dy: 30)
let k = min(inset.width / CGFloat(crop.width), inset.height / CGFloat(crop.height))
let dw = CGFloat(crop.width) * k, dh = CGFloat(crop.height) * k
ctx.draw(crop, in: CGRect(x: tile.midX - dw / 2, y: tile.maxY - 30 - dh, width: dw, height: dh))
ctx.restoreGState()

let dest = CGImageDestinationCreateWithURL(outPNG as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(outPNG.path)")
