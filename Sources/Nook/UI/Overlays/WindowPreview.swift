import ScreenCaptureKit
import SwiftUI
import NookKit

/// A stream lives only while its card is visible. Keep at most one pending frame.
private final class PreviewOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    let frames = AsyncStream<CGImage>.makeStream(bufferingPolicy: .bufferingNewest(1))

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let info = (CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              info[.status] as? Int == SCFrameStatus.complete.rawValue,
              let buffer = sample.imageBuffer else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        if let frame = Self.context.createCGImage(image, from: image.extent) {
            frames.continuation.yield(frame)
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        frames.continuation.finish()
    }
}

struct WindowPreview: View {
    let window: SCWindow?
    let icon: NSImage
    let viewportWidth: CGFloat
    @State private var visible = false
    @State private var frame: CGImage?

    var body: some View {
        ZStack {
            if let frame {
                Image(decorative: frame, scale: 1).resizable().scaledToFit()
            } else {
                Image(nsImage: icon).resizable().frame(width: 64, height: 64)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 9))
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .accessibilityHidden(true)
        .onGeometryChange(for: Bool.self) { geometry in
            // Scroll content margins narrow the native visibility test to the center card.
            let bounds = geometry.frame(in: .named("windowStrip"))
            return bounds.maxX > 0 && bounds.minX < viewportWidth
        } action: { visible = $0 }
        .task(id: visible ? window?.windowID : nil) {
            frame = nil
            guard visible, let window else { return }
            // Avoid opening streams for cards passing through during a fast flick.
            do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
            let filter = SCContentFilter(desktopIndependentWindow: window)
            guard let size = WindowSearch.previewSize(filter.contentRect.size, pixelScale: CGFloat(filter.pointPixelScale)) else { return }
            let config = SCStreamConfiguration()
            config.width = Int(size.width)
            config.height = Int(size.height)
            config.minimumFrameInterval = CMTime(value: 1, timescale: 15)
            config.queueDepth = 3
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            let output = PreviewOutput()
            let stream = SCStream(filter: filter, configuration: config, delegate: output)
            do {
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "nook.preview", qos: .userInitiated))
                try await stream.startCapture()
            } catch { return }
            for await image in output.frames.stream {
                if Task.isCancelled { break }
                frame = image
            }
            if !Task.isCancelled { frame = nil }
            try? await stream.stopCapture()
        }
    }
}
