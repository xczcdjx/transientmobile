import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()

    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    styleMask.insert(.fullSizeContentView)

    contentMinSize = NSSize(width: 414, height: 736)
    let contentSize = contentRect(forFrameRect: frame).size
    setContentSize(NSSize(
      width: 1080,
      height: max(contentSize.height, contentMinSize.height)
    ))
  }
}
