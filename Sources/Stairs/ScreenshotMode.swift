import Foundation
import simd
import StairsCore
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// Launch arguments that put Stairstep in a known state for screenshots, as
/// `scripts/screenshots.sh` passes them. Without `-ScreenshotMode YES` none of
/// them does anything.
///
///     -ScreenshotMode YES          settings stay off iCloud, the pointer
///                                  highlights nothing, and `ScreenshotReady`
///                                  appears in the temporary folder once the
///                                  model is on screen
///     -OpenDemoModel YES           (iOS) opens the bundled demo model rather
///                                  than the document launch screen
///     -ScreenshotCamera 35,24,1    the camera's azimuth and elevation around the
///                                  model, in degrees, and its distance as a
///                                  multiple of the opening view's; three more
///                                  numbers move the point it looks at, in
///                                  millimetres from the model's centre
///     -ScreenshotSection x:0       a cross section on that axis, at that model
///                                  coordinate in millimetres
///     -ScreenshotMeasure "0,20,-13.333;0,6.667,-6.667"
///                                  the ruler on, measuring between two vertices,
///                                  in model coordinates in millimetres
///     -ScreenshotWindow 720x560    (macOS) the window's size in points, at the
///                                  top left of the screen and in front
///
/// Model coordinates are the scene's, which is the file's turned Y-up: a point
/// (x, y, z) in a STEP file is (x, z, -y) here. Light and dark come from the
/// app's own setting, `-theme light|dark`. Each argument lasts for that run
/// only and is never saved: the argument domain sits above the app's settings.
enum ScreenshotMode {
    private static var defaults: UserDefaults { .standard }

    static var isOn: Bool { defaults.bool(forKey: "ScreenshotMode") }

    /// Whether to open the bundled demo model as the app starts.
    static var opensDemoModel: Bool { isOn && defaults.bool(forKey: "OpenDemoModel") }

    /// The cross section to start with, from `-ScreenshotSection axis:offset`.
    static var section: StepSectionPlane? {
        guard isOn, let text = defaults.string(forKey: "ScreenshotSection") else { return nil }
        let parts = text.lowercased().split(separator: ":")
        guard parts.count == 2,
              let axis = StepSectionAxis(rawValue: String(parts[0])),
              let offset = Float(parts[1]) else { return nil }
        return StepSectionPlane(isEnabled: true, axis: axis, offset: offset)
    }

    /// The measurement to show, from `-ScreenshotMeasure "x,y,z;x,y,z"`. The
    /// measurement tool keeps its points in world space, which is model space
    /// moved so the model's centre is at the origin.
    static func measurement(center: SIMD3<Float>) -> StepMeasurement? {
        guard isOn, let text = defaults.string(forKey: "ScreenshotMeasure") else { return nil }
        let points = text.split(separator: ";").compactMap { numbers(in: $0) }.filter { $0.count == 3 }
        guard points.count == 2 else { return nil }
        let start = SIMD3(points[0][0], points[0][1], points[0][2]) - center
        let end = SIMD3(points[1][0], points[1][1], points[1][2]) - center
        return StepMeasurement(
            isActive: true,
            start: StepMeasurePoint(position: start, kind: .vertex),
            end: StepMeasurePoint(position: end, kind: .vertex)
        )
    }

    /// Where the camera starts, from `-ScreenshotCamera azimuth,elevation,distance[,x,y,z]`.
    /// Azimuth 0 looks from +Z, the front of a model drawn Y-up, and grows
    /// towards +X; the opening view is about 34.8, 23.9, 1.
    static func cameraState(for bounds: StepBounds) -> StepSceneCameraState? {
        guard isOn, let text = defaults.string(forKey: "ScreenshotCamera"),
              let values = numbers(in: Substring(text)), values.count == 3 || values.count == 6 else { return nil }
        let azimuth = values[0] * .pi / 180
        let elevation = values[1] * .pi / 180
        // The distance StepSceneFactory's opening camera keeps from the model.
        let openingDistance = max(bounds.largestDimension, 10) * 1.25 * simd_length(SIMD3<Float>(0.80, 0.62, 1.15))
        let target = values.count == 6 ? SIMD3(values[3], values[4], values[5]) : .zero
        let back = SIMD3(cos(elevation) * sin(azimuth), sin(elevation), cos(elevation) * cos(azimuth))
        let position = target + back * openingDistance * values[2]
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), back))
        let up = simd_cross(back, right)
        // A SceneKit node transform, row by row: the camera's axes, then its place.
        return StepSceneCameraState(transform: [
            right.x, right.y, right.z, 0,
            up.x, up.y, up.z, 0,
            back.x, back.y, back.z, 0,
            position.x, position.y, position.z, 1,
        ])
    }

    private static func numbers(in text: Substring) -> [Float]? {
        let values = text.split(separator: ",").map { Float($0.trimmingCharacters(in: .whitespaces)) }
        return values.contains(nil) ? nil : values.compactMap { $0 }
    }

    /// A file that says the model is on screen with its camera, section and
    /// measurement, for a screenshot run to wait for: the document launch
    /// screen can stand blank for a while first, which looks finished.
    static var readyMarker: URL { URL.temporaryDirectory.appending(path: "ScreenshotReady") }

    /// Called once, as the app starts.
    static func start() {
        guard isOn else { return }
        try? FileManager.default.removeItem(at: readyMarker)
        #if os(iOS)
        if opensDemoModel {
            openDemoModel()
        }
        #endif
    }

    /// Called once the model has loaded and the measurement tool is ready.
    static func markReady() {
        guard isOn else { return }
        FileManager.default.createFile(atPath: readyMarker.path, contents: nil)
    }

    #if os(iOS)
    /// Opens a copy of the bundled demo model as though it had been picked in
    /// the launch screen's document browser. The copy is in the app's
    /// temporary folder: one in Documents, which the Files service watches,
    /// takes the best part of a minute to open. The launch screen's own demo
    /// button would make a new document, which needs a tap and a place to save.
    private static func openDemoModel() {
        guard let source = StairsDemoModel.url else { return }
        let copy = URL.temporaryDirectory.appending(path: source.lastPathComponent)
        try? FileManager.default.removeItem(at: copy)
        try? FileManager.default.copyItem(at: source, to: copy)
        Task {
            // The browser exists once the first scene has connected.
            for _ in 0..<100 {
                if let browser = launchBrowser() {
                    browser.delegate?.documentBrowser?(browser, didPickDocumentsAt: [copy])
                    return
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
            NSLog("Stairstep: no document browser to open the demo model with")
        }
    }

    /// The browser of the document launch screen.
    private static func launchBrowser() -> UIDocumentBrowserViewController? {
        func search(_ controller: UIViewController?) -> UIDocumentBrowserViewController? {
            guard let controller else { return nil }
            if let launching = controller as? UIDocumentViewController {
                return launching.launchOptions.browserViewController
            }
            return controller.children.lazy.compactMap(search).first ?? search(controller.presentedViewController)
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                if let browser = search(window.rootViewController) {
                    return browser
                }
            }
        }
        return nil
    }
    #endif

    #if os(macOS)
    /// The window size the screenshot wants, from `-ScreenshotWindow WxH`.
    static var windowSize: CGSize? {
        guard isOn, let text = defaults.string(forKey: "ScreenshotWindow") else { return nil }
        let parts = text.lowercased().split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
    }

    /// Gives a document window the screenshot's size, near the top left of
    /// the screen, and brings the app to the front so the window draws as the
    /// active one. Called in place of restoring the saved frame.
    static func place(_ window: NSWindow, size: CGSize) {
        // After SwiftUI has given the window its own size.
        DispatchQueue.main.async {
            let visible = window.screen?.visibleFrame ?? .zero
            window.isRestorable = false
            window.setFrame(
                NSRect(x: visible.minX + 40, y: visible.maxY - size.height - 40,
                       width: size.width, height: size.height),
                display: true
            )
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }
    #endif
}
