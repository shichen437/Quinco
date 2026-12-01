import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// 顶栏拖动状态：local event monitor 与按下时的鼠标位置 / 窗口原点。
  private var dragMonitor: Any?
  private var dragStartMouse = NSPoint.zero
  private var dragStartOrigin = NSPoint.zero

  /// 无边框窗口默认不能成为 key window（AppKit 对 borderless 的默认行为），
  /// 键盘事件不会路由到 Flutter 视图，导致文本框无法输入；这里显式放开。
  /// 同时放开 canBecomeMain，保证菜单快捷键等主窗口事件也正常。
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // 自绘红绿灯：去掉系统标题栏，只保留缩放 / 最小化能力。
    self.styleMask = [.borderless, .closable, .resizable, .miniaturizable]
    self.isMovableByWindowBackground = true

    // 窗口最小尺寸限制：不允许缩小到 800×600 以下。
    self.minSize = NSSize(width: 800, height: 600)

    // 窗口四周圆角：把 contentView（Flutter 的 wrapper 视图）裁剪成圆角，
    // 同时让窗口背景透明，圆角外露出下方内容。半径与内容区卡片（radiusXl）一致。
    self.backgroundColor = .clear
    self.isOpaque = false
    if let contentView = self.contentView {
      contentView.wantsLayer = true
      contentView.layer?.cornerRadius = 10
      contentView.layer?.masksToBounds = true
      // 内容随窗口一起缩放。
      contentView.autoresizingMask = [.width, .height]
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    // 红绿灯按钮的功能通道：关闭 / 最小化 / 缩放（最大化）。
    let windowChannel = FlutterMethodChannel(
      name: "quinco/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    windowChannel.setMethodCallHandler { (call, result) in
      switch call.method {
      case "close":
        self.close()
      case "minimize":
        self.miniaturize(nil)
      case "maximize":
        self.zoom(nil)
      case "dragStart":
        self.startWindowDrag()
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }

    super.awakeFromNib()
  }

  /// 顶栏按下后接管拖动：直接用鼠标绝对位置移动窗口，保证跟手。
  ///
  /// 不用 Flutter 的 delta 累加：那样受手势识别延迟与指针事件合并影响，窗口会滞后。
  private func startWindowDrag() {
    if let monitor = dragMonitor {
      NSEvent.removeMonitor(monitor)
      dragMonitor = nil
    }
    dragStartMouse = NSEvent.mouseLocation
    dragStartOrigin = self.frame.origin
    if #available(macOS 14.0, *) {
      dragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) {
        [weak self] event in
        guard let self = self else { return event }
        switch event.type {
        case .leftMouseDragged:
          let mouse = NSEvent.mouseLocation
          self.setFrameOrigin(
            NSPoint(
              x: self.dragStartOrigin.x + mouse.x - self.dragStartMouse.x,
              y: self.dragStartOrigin.y + mouse.y - self.dragStartMouse.y))
        case .leftMouseUp:
          if let monitor = self.dragMonitor {
            NSEvent.removeMonitor(monitor)
            self.dragMonitor = nil
          }
        default:
          break
        }
        return event
      }
    }
  }
}
