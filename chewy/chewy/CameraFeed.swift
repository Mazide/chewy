import AVFoundation
import SwiftUI

/// The back camera of the phone: a live picture and one photo at a time.
/// AVFoundation wants its session driven from one queue off the main thread.
nonisolated final class CameraFeed: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    /// The simulator and some tablets have no camera. Then the gallery is the only way.
    static let hasCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil

    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "chewy.camera")
    /// The layer of the screen is changed on the main thread only; the box lets it travel between queues.
    private struct Screen: @unchecked Sendable { let layer: AVCaptureVideoPreviewLayer }

    private var camera: AVCaptureDevice?
    private var screen: Screen?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var turning: NSKeyValueObservation?
    private var waiting: CheckedContinuation<Data?, Never>?
    private var taken: Data?

    func start() {
        queue.async { [self] in
            if camera == nil { connect() }
            if camera != nil, !session.isRunning { session.startRunning() }
        }
    }
    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    /// Shows the live picture on a layer of the screen and keeps it upright.
    func show(on layer: AVCaptureVideoPreviewLayer) {
        layer.session = session
        layer.videoGravity = .resizeAspectFill
        let screen = Screen(layer: layer)
        queue.async { [self] in
            self.screen = screen
            follow()
        }
    }

    private func connect() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device)
        else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        guard !session.inputs.isEmpty, !session.outputs.isEmpty else { return }
        camera = device
        follow()
    }

    /// The phone can be held any way: the live picture follows the screen, a photo follows gravity.
    private func follow() {
        guard let camera, let screen, rotation == nil else { return }
        let rotation = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: screen.layer)
        self.rotation = rotation
        turning = rotation.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) {
            coordinator, _ in
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            DispatchQueue.main.async {
                guard let link = screen.layer.connection, link.isVideoRotationAngleSupported(angle) else { return }
                link.videoRotationAngle = angle
            }
        }
    }

    /// The file of one photo, or `nil` if the camera could not take it.
    func shoot() async -> Data? {
        await withCheckedContinuation { answer in
            queue.async { [self] in
                guard camera != nil, session.isRunning, waiting == nil else { return answer.resume(returning: nil) }
                if let rotation, let link = output.connection(with: .video) {
                    let angle = rotation.videoRotationAngleForHorizonLevelCapture
                    if link.isVideoRotationAngleSupported(angle) { link.videoRotationAngle = angle }
                }
                waiting = answer
                taken = nil
                output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?
    ) {
        let file = error == nil ? photo.fileDataRepresentation() : nil
        queue.async { [self] in taken = file }
    }

    /// Always the last call about a photo, with or without a file.
    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor settings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        queue.async { [self] in
            waiting?.resume(returning: taken)
            waiting = nil
            taken = nil
        }
    }
}

/// The live picture of the camera behind the controls.
struct CameraPreview: UIViewRepresentable {
    let feed: CameraFeed

    final class Lens: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
    func makeUIView(context: Context) -> Lens {
        let lens = Lens()
        if let layer = lens.layer as? AVCaptureVideoPreviewLayer { feed.show(on: layer) }
        return lens
    }
    func updateUIView(_ lens: Lens, context: Context) {}
}
