import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Replicates the Picsart-style effect shown in the screenshot:
/// 1. Apply a Pixelize filter to the image (Amount ≈ 1)
/// 2. Blend that pixelized layer on top of the original using "Hard Light"
/// 3. Overlay THAT result on top of the original image at a user-chosen opacity
enum PixelOverlayProcessor {

    private static let context = CIContext()

    /// - Parameters:
    ///   - uiImage: the image the user uploaded
    ///   - pixelizeAmount: Core Image's CIPixellate `scale` is the pixel BLOCK SIZE
    ///     in points, not a 0...1 "amount" — Picsart's "Amount" slider is its own
    ///     internal scale and does not map 1:1 to this number. To get the strongly
    ///     blocky look (like the reference image), you want a block size that's
    ///     roughly 1/30–1/40th of the image's shorter dimension. Default here is 40,
    ///     which reads as "chunky" on a typical phone photo — expose this as a slider
    ///     (see ContentView) so the user can match it to their own image's resolution.
    ///   - opacity: 0...1, how strongly the hard-light-pixelized layer shows over the
    ///     original. For the fully-pixelated look in the reference image, this should
    ///     be close to 1.0 — a mid-range opacity gives a much softer, partial blend.
    static func process(uiImage: UIImage, pixelizeAmount: Double = 40, opacity: Double) -> UIImage? {
        guard let ciImage = CIImage(image: uiImage) else { return nil }
        let extent = ciImage.extent

        // 1. Pixelize
        let pixelate = CIFilter.pixellate()
        pixelate.inputImage = ciImage
        pixelate.scale = Float(pixelizeAmount)
        guard let pixelated = pixelate.outputImage?.cropped(to: extent) else { return nil }

        // 2. Hard Light blend: pixelated layer ON TOP of the original
        let hardLight = CIFilter.hardLightBlendMode()
        hardLight.inputImage = pixelated       // top layer
        hardLight.backgroundImage = ciImage    // bottom layer (original)
        guard let hardLightResult = hardLight.outputImage?.cropped(to: extent) else { return nil }

        // 3. Overlay the hard-light result back onto the ORIGINAL at the chosen opacity
        guard let final = overlay(hardLightResult, onTopOf: ciImage, opacity: opacity, extent: extent) else {
            return nil
        }

        guard let cgImage = context.createCGImage(final, from: extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: uiImage.scale, orientation: uiImage.imageOrientation)
    }

    /// Composites `overlayImage` on top of `baseImage` using plain alpha opacity (source-over),
    /// which is what "add it on top as an overlay with opacity X" means.
    private static func overlay(_ overlayImage: CIImage, onTopOf baseImage: CIImage, opacity: Double, extent: CGRect) -> CIImage? {
        let clamped = max(0, min(1, opacity))

        // Scale down the overlay's alpha channel to the requested opacity.
        let alphaMatrix = CIFilter.colorMatrix()
        alphaMatrix.inputImage = overlayImage
        alphaMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: CGFloat(clamped))
        guard let fadedOverlay = alphaMatrix.outputImage?.cropped(to: extent) else { return nil }

        let composite = CIFilter.sourceOverCompositing()
        composite.inputImage = fadedOverlay
        composite.backgroundImage = baseImage
        return composite.outputImage?.cropped(to: extent)
    }
}
