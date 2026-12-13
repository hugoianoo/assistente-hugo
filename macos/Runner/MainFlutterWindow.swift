import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    // Passa os argumentos (ex.: --widget) para o app.
    let args = Array(CommandLine.arguments.dropFirst())
    let project = FlutterDartProject()
    project.dartEntrypointArguments = args
    let flutterViewController = FlutterViewController(project: project)
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    if args.contains("--widget") {
      prepararWidget()
    } else {
      lembrarLugar(chave: "AppFrame")
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  /// App completo: volta no mesmo tamanho e lugar em que foi deixado.
  private func lembrarLugar(chave: String) {
    if let salvo = UserDefaults.standard.string(forKey: chave) {
      let r = NSRectFromString(salvo)
      if r.width >= 400 && r.height >= 300 && NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r) }) {
        self.setFrame(r, display: true)
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
      guard let self = self else { return }
      if let salvo = UserDefaults.standard.string(forKey: chave) {
        let r = NSRectFromString(salvo)
        if r.width >= 400 && r.height >= 300 && NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r) }) {
          self.setFrame(r, display: true)
        }
      }
      for nome in [NSWindow.didResizeNotification, NSWindow.didMoveNotification] {
        NotificationCenter.default.addObserver(forName: nome, object: self, queue: .main) { _ in
          UserDefaults.standard.set(NSStringFromRect(self.frame), forKey: chave)
        }
      }
    }
  }

  /// Widget: janelinha no canto direito, sem botões, fora do Dock,
  /// e o Mac lembra o tamanho e o lugar onde você deixou.
  private func prepararWidget() {
    NSApp.setActivationPolicy(.accessory)
    self.title = "Assistente — widget"
    self.styleMask.insert(.fullSizeContentView)
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
      self.standardWindowButton(b)?.isHidden = true
    }
    self.contentMinSize = NSSize(width: 190, height: 170)
    self.collectionBehavior = [.canJoinAllSpaces, .stationary]
    // Aplica o tamanho depois que o app termina de montar a janela.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
      guard let self = self else { return }
      let salvo = UserDefaults.standard.string(forKey: "WidgetFrame")
      var r = salvo.map { NSRectFromString($0) } ?? .zero
      if r.width < 150 || r.height < 150, let tela = NSScreen.main?.visibleFrame {
        let w: CGFloat = 330, h: CGFloat = 560
        r = NSRect(x: tela.maxX - w - 16, y: tela.maxY - h - 16, width: w, height: h)
      }
      self.setFrame(r, display: true)
      for nome in [NSWindow.didResizeNotification, NSWindow.didMoveNotification] {
        NotificationCenter.default.addObserver(forName: nome, object: self, queue: .main) { _ in
          UserDefaults.standard.set(NSStringFromRect(self.frame), forKey: "WidgetFrame")
        }
      }
    }
  }
}
