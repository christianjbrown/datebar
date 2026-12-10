import AppKit
import DateBarKit

MainActor.assumeIsolated {
    let delegate = AppDelegate(makeController: AppComposition.makeController)
    AppLauncher.run(NSApplication.shared, delegate: delegate)
}
