// Writes the app icon's .iconset folder to the path given. build.sh turns it into AppIcon.icns.
import Foundation
import DateBarKit

try AppIconWriter.writeIconset(to: URL(fileURLWithPath: CommandLine.arguments[1]))
