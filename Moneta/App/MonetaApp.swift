import SwiftUI

@main
struct MonetaApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if DesignGallery.isRequested {
                DesignGallery()
            } else {
                Text(AppInfo.displayName)
            }
            #else
            Text(AppInfo.displayName)
            #endif
        }
    }
}
