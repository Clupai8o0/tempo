import AVFoundation
import PhotosUI
import SwiftUI
import TempoCore
import UIKit

/// A photo that was taken or picked, already small and without its place, time or camera details.
struct ChosenPhoto: Sendable {
    let jpeg: Data
    /// When an older photo was taken, if it says so.
    let takenAt: Date?
}

/// Take a photo or pick one. Hands over the small copy that is kept; the original is not held on to.
struct PhotoChoice: View {
    let width: Int
    let quality: Double
    let onPhoto: (ChosenPhoto) -> Void
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = false
    @State private var library = false
    @State private var picked: PhotosPickerItem?
    @State private var shot: Shot?
    @State private var problem: String?
    @State private var denied = false

    /// A camera photo on its way to being made small.
    private struct Shot: Equatable {
        let id = UUID()
        let image: UIImage

        static func == (a: Shot, b: Shot) -> Bool {
            a.id == b.id
        }
    }

    var body: some View {
        let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)
        VStack(alignment: .leading, spacing: 10) {
            if hasCamera && !denied {
                TButton("Take a photo", icon: "camera", fill: true) {
                    Task {
                        if await AVCaptureDevice.requestAccess(for: .video) {
                            camera = true
                        } else {
                            denied = true
                        }
                    }
                }
                .accessibilityIdentifier("take-photo")
            }
            TButton("Pick from photos", kind: hasCamera && !denied ? .soft : .accent, fill: true) {
                library = true
            }
            .accessibilityIdentifier("pick-photo")
            if denied {
                Text("Tempo may not use the camera. You can change that in Settings.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 6)
                LinkButton("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
            if let problem {
                Text(problem)
                    .type(.small)
                    .foregroundStyle(palette.danger)
                    .padding(.top, 6)
            }
        }
        .fullScreenCover(isPresented: $camera) {
            Camera { image in
                camera = false
                shot = image.map(Shot.init(image:))
            }
            .overlay(scenePhase == .active ? .clear : .black)
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $library, selection: $picked, matching: .images)
        .task(id: picked) {
            if let picked {
                let data = try? await picked.loadTransferable(type: Data.self)
                await use { data }
                self.picked = nil
            }
        }
        .task(id: shot) {
            if let shot {
                let image = shot.image
                await use { image.jpegData(compressionQuality: 0.9) }
            }
        }
    }

    /// Leaving the sheet cancels this, so a slow photo is not read behind the person's back.
    /// A camera photo takes a moment to encode, so `photo` runs off the main thread too.
    private func use(_ photo: @escaping @Sendable () -> Data?) async {
        let (width, quality) = (width, quality)
        let small = await Task.detached(priority: .userInitiated) { () -> ChosenPhoto? in
            guard let data = photo(), let jpeg = PhotoFile.shrink(data, width: width, quality: quality) else {
                return nil
            }
            return ChosenPhoto(jpeg: jpeg, takenAt: PhotoFile.takenAt(data, zone: .current))
        }.value
        guard !Task.isCancelled else {
            return
        }
        guard let small else {
            problem = "That photo did not open. Try another one."
            return
        }
        problem = nil
        onPhoto(small)
    }
}

/// The system camera: tap to focus, pinch to zoom and a light, all as people know them.
private struct Camera: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(done: done)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void

        init(done: @escaping (UIImage?) -> Void) {
            self.done = done
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            done(nil)
        }
    }
}
