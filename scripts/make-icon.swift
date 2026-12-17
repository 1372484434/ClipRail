// Original ClipRail icon. Draw at 1024 px, then let the build generate the iconset.
import AppKit

func ink(_ value: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(value >> 16) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255, alpha: alpha)
}

func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: height),
                 xRadius: radius, yRadius: radius)
}

func paint(_ path: NSBezierPath, _ colors: [Int], _ angle: CGFloat = -90) {
    NSGradient(colors: colors.map { ink($0) })!.draw(in: path, angle: angle)
}

func lift(_ path: NSBezierPath, _ offset: CGFloat, _ blur: CGFloat, _ alpha: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -offset)
    shadow.shadowColor = ink(0x061731, alpha)
    shadow.shadowBlurRadius = blur
    shadow.set()
    ink(0x112845).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
}

let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

let tile = box(100, 100, 824, 824, 190)
lift(tile, 14, 25, 0.28)
paint(tile, [0x4165ac, 0x163362, 0x0b1838], -65)
ink(0xffffff, 0.21).setStroke()
tile.lineWidth = 4
tile.stroke()

// A polished rail across the upper third, a pair of stacked prints and a spring clip.
let rail = box(146, 731, 732, 25, 12.5)
lift(rail, 7, 8, 0.50)
paint(rail, [0xffffff, 0xbedaf8, 0x789ccd])
NSGraphicsContext.saveGraphicsState()
let tilt = NSAffineTransform()
tilt.translateX(by: 512, yBy: 475)
tilt.rotate(byDegrees: 10)
tilt.concat()
let back = box(-272, -214, 544, 432, 51)
lift(back, 13, 20, 0.50)
paint(back, [0x97f4e3, 0x31c2cf, 0x1b90ac], -55)
NSGraphicsContext.restoreGraphicsState()

let photo = box(240, 238, 544, 446, 52)
lift(photo, 15, 21, 0.44)
paint(photo, [0xffffff, 0xe7f2ff], -65)
NSGraphicsContext.saveGraphicsState()
let sky = box(272, 272, 480, 380, 26)
sky.addClip()
paint(sky, [0x4ebbea, 0x9feade, 0xfaf2bd])
ink(0xfff9ca).setFill()
NSBezierPath(ovalIn: NSRect(x: 590, y: 465, width: 105, height: 105)).fill()

func ridge(_ coords: [(CGFloat, CGFloat)], _ colors: [Int]) {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 220, y: 220))
    for (x, y) in coords { path.line(to: NSPoint(x: x, y: y)) }
    path.line(to: NSPoint(x: 804, y: 220))
    path.close()
    paint(path, colors, -85)
}
ridge([(220, 351), (419, 544), (679, 281), (804, 290)], [0x158b9f, 0x1a5387])
ridge([(220, 340), (364, 391), (467, 350), (635, 462), (804, 338)], [0x236198, 0x142856])
NSGraphicsContext.restoreGraphicsState()

let clasp = box(447, 589, 130, 215, 47)
lift(clasp, 9, 14, 0.35)
paint(clasp, [0xffdf88, 0xffad32, 0xf27121])
let groove = box(477, 739, 70, 21, 10.5)
paint(groove, [0xbb4f11, 0xe98222])
paint(box(477, 733, 70, 19, 9.5), [0xffffff, 0xb7d6ec, 0x6c92b8])
ink(0xffffff, 0.33).setStroke()
clasp.lineWidth = 3
clasp.stroke()
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
