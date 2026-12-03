import AppKit
import WebKit
import Darwin

private struct ViewerDocument: Decodable {
    let version: Int
    let kind: String
    let subject: String
    let html: String
    let plain: String
}

private final class ViewerWebView: WKWebView {
    var handleKey: ((NSEvent) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if handleKey?(event) == true { return }
        super.keyDown(with: event)
    }
}

@MainActor
private final class MailViewer: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, NSSearchFieldDelegate {
    private let titleLabel = NSTextField(labelWithString: "MailViewer")
    private let statusLabel = NSTextField(labelWithString: "Sicherheitsfilter wird geladen …")
    private let searchField = NSSearchField()
    private var window: NSWindow?
    private var contentView: NSView?
    private var webView: ViewerWebView?
    private var textView: NSTextView?
    private var ruleList: WKContentRuleList?
    private var ruleFailed = false
    private var pendingURL: URL?
    private var currentURL: URL?
    private var currentDocument: ViewerDocument?
    private var generation = 0
    private var liveTimer: Timer?
    private var liveModification: Date?
    private var liveSequence = 0
    private var searchText = ""
    private var pendingG = false
    private var hints: [URL] = []
    private var hintsActive = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenu()
        makeWindow()
        compileBlockingRules()
        if CommandLine.arguments.count > 1 {
            openDocument(at: URL(fileURLWithPath: CommandLine.arguments[1]))
        }
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        openDocument(at: URL(fileURLWithPath: filename))
        return true
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        if let filename = filenames.last { openDocument(at: URL(fileURLWithPath: filename)) }
        sender.reply(toOpenOrPrint: .success)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        if let url = currentURL, currentDocument?.kind != "live" { removeDocument(url) }
    }

    private func installMenu() {
        let main = NSMenu()
        let app = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "MailViewer beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        app.submenu = appMenu
        main.addItem(app)
        let file = NSMenuItem()
        let fileMenu = NSMenu(title: "Ablage")
        fileMenu.addItem(NSMenuItem(title: "Fenster schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        file.submenu = fileMenu
        main.addItem(file)
        let edit = NSMenuItem()
        let editMenu = NSMenu(title: "Bearbeiten")
        editMenu.addItem(NSMenuItem(title: "Kopieren", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Suchen", action: #selector(showSearch), keyEquivalent: "f"))
        edit.submenu = editMenu
        main.addItem(edit)
        NSApp.mainMenu = main
    }

    private func makeWindow() {
        let frame = NSRect(x: 0, y: 0, width: 900, height: 720)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "MailViewer"
        window.minSize = NSSize(width: 440, height: 300)
        window.center()
        let root = NSView(frame: frame)
        root.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = root

        let header = NSVisualEffectView()
        header.material = .headerView
        header.blendingMode = .withinWindow
        header.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(header)
        titleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        searchField.placeholderString = "Suchen"
        searchField.delegate = self
        searchField.isHidden = true
        searchField.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(titleLabel)
        header.addSubview(statusLabel)
        header.addSubview(searchField)

        let body = NSView()
        body.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(body)
        contentView = body
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            header.topAnchor.constraint(equalTo: root.topAnchor),
            header.heightAnchor.constraint(equalToConstant: 55),
            titleLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            titleLabel.topAnchor.constraint(equalTo: header.topAnchor, constant: 7),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: searchField.leadingAnchor, constant: -12),
            statusLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            statusLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),
            searchField.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),
            searchField.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            searchField.widthAnchor.constraint(equalToConstant: 220),
            body.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            body.topAnchor.constraint(equalTo: header.bottomAnchor),
            body.bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])
        self.window = window
        showText("MailViewer ist bereit.")
        window.orderFront(nil)
    }

    private func compileBlockingRules() {
        let rules = #"[{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]"#
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "MailViewerBlockNetworkV1",
                                                             encodedContentRuleList: rules) { [weak self] list, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.ruleList = list
                self.ruleFailed = list == nil || error != nil
                if self.ruleFailed {
                    self.statusLabel.stringValue = "Sicherheitsfilter fehlgeschlagen · nur Text"
                } else {
                    self.statusLabel.stringValue = "Netz gesperrt · JavaScript aus"
                }
                if let url = self.pendingURL {
                    self.pendingURL = nil
                    self.openDocument(at: url)
                }
            }
        }
    }

    private func allowedFile(_ url: URL) -> Bool {
        guard url.pathExtension == "nmailview" else { return false }
        let path = url.standardizedFileURL.path
        let cache = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache/nvim-mail").path
        let roots = [cache + "/nmail-html/", cache + "/nmail-live/"]
        guard roots.contains(where: { path.hasPrefix($0) }) else { return false }
        let parts = URL(fileURLWithPath: path).pathComponents
        var current = ""
        for (index, part) in parts.enumerated() {
            if part == "/" { current = "/"; continue }
            current = (current as NSString).appendingPathComponent(part)
            var info = stat()
            guard lstat(current, &info) == 0, (info.st_mode & S_IFMT) != S_IFLNK else { return false }
            guard current == cache || current.hasPrefix(cache + "/") else { continue }
            guard info.st_uid == getuid() else { return false }
            if index == parts.count - 1 {
                guard (info.st_mode & S_IFMT) == S_IFREG, info.st_size <= 20 * 1024 * 1024,
                      (info.st_mode & 0o077) == 0 else { return false }
            } else {
                guard (info.st_mode & S_IFMT) == S_IFDIR, (info.st_mode & 0o077) == 0 else { return false }
            }
        }
        return true
    }

    nonisolated private static func readPrivate(_ url: URL) -> Data? {
        let descriptor = open(url.path, O_RDONLY | O_NOFOLLOW)
        guard descriptor >= 0 else { return nil }
        defer { close(descriptor) }
        var info = stat()
        guard fstat(descriptor, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_uid == getuid(), (info.st_mode & 0o077) == 0,
              info.st_size <= 20 * 1024 * 1024 else { return nil }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: false)
        guard let data = try? handle.read(upToCount: 20 * 1024 * 1024 + 1),
              data.count <= 20 * 1024 * 1024 else { return nil }
        return data
    }

    private func removeDocument(_ url: URL) {
        guard allowedFile(url) else { return }
        _ = unlink(url.path)
        _ = rmdir(url.deletingLastPathComponent().path)
    }

    private func openDocument(at url: URL) {
        if let previous = currentURL, previous != url, currentDocument?.kind != "live" {
            removeDocument(previous)
        }
        generation += 1
        let token = generation
        liveTimer?.invalidate()
        liveTimer = nil
        currentURL = nil
        currentDocument = nil
        webView?.stopLoading()
        showText("Nachricht wird geladen …")
        titleLabel.stringValue = "MailViewer"
        hints = []
        hintsActive = false
        liveSequence = 0
        guard ruleList != nil || ruleFailed else {
            pendingURL = url
            return
        }
        guard allowedFile(url) else {
            statusLabel.stringValue = "Datei abgewiesen"
            showText("Nur private MailViewer-Dokumente aus dem Mailprofil sind erlaubt.")
            return
        }
        statusLabel.stringValue = "Lädt …"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.readPrivate(url)
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                guard let result, let document = try? JSONDecoder().decode(ViewerDocument.self, from: result),
                      document.version == 1, ["received", "draft", "live"].contains(document.kind) else {
                    self.statusLabel.stringValue = "Dokument beschädigt"
                    self.showText("Die Vorschau konnte nicht gelesen werden.")
                    return
                }
                self.currentURL = url
                self.currentDocument = document
                self.titleLabel.stringValue = (document.kind == "received" ? "Nachricht" : document.kind == "draft" ? "Versandvorschau" : "Live-Vorschau")
                    + (document.subject.isEmpty ? "" : " · " + document.subject)
                self.render(document)
                if document.kind != "live" {
                    self.window?.makeFirstResponder(self.webView)
                    self.window?.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                }
                if document.kind == "live" { self.watchLive(url) }
            }
        }
    }

    private func render(_ document: ViewerDocument) {
        guard let ruleList, !ruleFailed else {
            statusLabel.stringValue = "Sicherheitsfilter fehlt · nur Text"
            showText(document.plain)
            return
        }
        contentView?.subviews.forEach { $0.removeFromSuperview() }
        textView = nil
        webView = nil
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.userContentController.add(ruleList)
        let view = ViewerWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = false
        view.handleKey = { [weak self] event in self?.handle(event) ?? false }
        view.translatesAutoresizingMaskIntoConstraints = false
        contentView?.addSubview(view)
        pin(view)
        webView = view
        view.loadHTMLString(document.html, baseURL: nil)
        statusLabel.stringValue = "Netz gesperrt · JavaScript aus"
    }

    private func pin(_ view: NSView) {
        guard let body = contentView else { return }
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            view.topAnchor.constraint(equalTo: body.topAnchor),
            view.bottomAnchor.constraint(equalTo: body.bottomAnchor),
        ])
    }

    private func showText(_ text: String) {
        contentView?.subviews.forEach { $0.removeFromSuperview() }
        webView = nil
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let view = NSTextView()
        view.isEditable = false
        view.isSelectable = true
        view.string = text
        view.font = .systemFont(ofSize: 14)
        scroll.documentView = view
        contentView?.addSubview(scroll)
        pin(scroll)
        textView = view
    }

    private func watchLive(_ url: URL) {
        liveModification = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]) as? Date
        liveTimer = Timer(timeInterval: 0.35, target: self, selector: #selector(checkLive), userInfo: nil, repeats: true)
        RunLoop.main.add(liveTimer!, forMode: .common)
    }

    @objc private func checkLive() {
        guard let url = currentURL, currentDocument?.kind == "live" else { return }
        guard let date = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]) as? Date else {
            liveTimer?.invalidate()
            liveTimer = nil
            liveSequence += 1
            currentURL = nil
            currentDocument = nil
            showText("Live-Vorschau beendet.")
            statusLabel.stringValue = "Live-Vorschau beendet"
            return
        }
        if date != liveModification {
            liveModification = date
            let token = generation
            liveSequence += 1
            let sequence = liveSequence
            DispatchQueue.global(qos: .userInitiated).async {
                let result = Self.readPrivate(url)
                DispatchQueue.main.async {
                    guard self.generation == token, self.liveSequence == sequence,
                          self.currentURL == url, self.currentDocument?.kind == "live", let result,
                          let document = try? JSONDecoder().decode(ViewerDocument.self, from: result),
                          document.kind == "live" else { return }
                    self.currentDocument = document
                    self.render(document)
                }
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if url.scheme == "about" && url.absoluteString == "about:blank" {
            decisionHandler(.allow)
            return
        }
        decisionHandler(.cancel)
        if action.navigationType == .linkActivated { confirmExternalLink(url) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        statusLabel.stringValue = "Darstellung fehlgeschlagen · nur Text"
        if let document = currentDocument { showText(document.plain) }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        statusLabel.stringValue = "Darstellung fehlgeschlagen · nur Text"
        if let document = currentDocument { showText(document.plain) }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }

    private func confirmExternalLink(_ url: URL) {
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty else {
            statusLabel.stringValue = "Link-Schema blockiert"
            return
        }
        let alert = NSAlert()
        alert.messageText = "Externen Link öffnen?"
        alert.informativeText = "Ziel: \(host)\n\n\(url.absoluteString)"
        alert.addButton(withTitle: "Im Standardbrowser öffnen")
        alert.addButton(withTitle: "Abbrechen")
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(url) }
    }

    @objc private func showSearch() {
        searchField.isHidden = false
        window?.makeFirstResponder(searchField)
    }

    func controlTextDidChange(_ obj: Notification) {
        searchText = searchField.stringValue
        find(backwards: false)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard control === searchField, selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        searchField.isHidden = true
        window?.makeFirstResponder(webView)
        return true
    }

    private func find(backwards: Bool) {
        guard !searchText.isEmpty, let webView else { return }
        let config = WKFindConfiguration()
        config.backwards = backwards
        config.wraps = true
        webView.find(searchText, configuration: config) { [weak self] result in
            self?.statusLabel.stringValue = result.matchFound ? "Netz gesperrt · JavaScript aus" : "Kein Treffer"
        }
    }

    private func runTrusted(_ script: String, completion: ((Any?) -> Void)? = nil) {
        guard let webView else { return }
        webView.evaluateJavaScript(script, in: nil, in: .defaultClient) { result in
            switch result {
            case .success(let value): completion?(value)
            case .failure: completion?(nil)
            }
        }
    }

    private func showHints() {
        let script = """
        (() => { document.querySelectorAll('[data-nmail-hint]').forEach(x => x.remove());
          const links = Array.from(document.querySelectorAll('a[href]')).filter(a => {
            const r = a.getBoundingClientRect(); return r.width > 0 && r.height > 0 && /^https?:$/.test(a.protocol);
          }).slice(0, 9);
          links.forEach((a, i) => { const r = a.getBoundingClientRect(); const h = document.createElement('span');
            h.dataset.nmailHint = '1'; h.textContent = String(i + 1); h.style.cssText =
            'position:fixed;z-index:2147483647;left:' + Math.max(0,r.left) + 'px;top:' + Math.max(0,r.top) +
            'px;background:#d08770;color:#192330;padding:1px 5px;border-radius:3px;font:bold 13px sans-serif';
            document.body.appendChild(h); });
          return links.map(a => a.href);
        })()
        """
        runTrusted(script) { [weak self] result in
            guard let self else { return }
            self.hints = (result as? [String] ?? []).compactMap(URL.init(string:))
            self.hintsActive = !self.hints.isEmpty
            self.statusLabel.stringValue = self.hintsActive ? "Link-Hint 1–\(self.hints.count) wählen · Esc abbricht" : "Keine externen Links sichtbar"
        }
    }

    private func clearHints() {
        hintsActive = false
        hints = []
        runTrusted("document.querySelectorAll('[data-nmail-hint]').forEach(x => x.remove());")
        statusLabel.stringValue = "Netz gesperrt · JavaScript aus"
    }

    private func handle(_ event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) { return false }
        let chars = event.characters ?? ""
        if event.keyCode == 53 {
            if hintsActive { clearHints() }
            else if !searchField.isHidden { searchField.isHidden = true; window?.makeFirstResponder(webView) }
            return true
        }
        if hintsActive {
            if let number = Int(chars), number >= 1, number <= hints.count {
                let url = hints[number - 1]
                clearHints()
                confirmExternalLink(url)
            }
            return true
        }
        if event.modifierFlags.contains(.control) {
            let controlKey = event.charactersIgnoringModifiers ?? ""
            if controlKey == "d" { runTrusted("window.scrollBy(0,innerHeight/2)"); return true }
            if controlKey == "u" { runTrusted("window.scrollBy(0,-innerHeight/2)"); return true }
            return false
        }
        if event.modifierFlags.contains(.option) { return false }
        if pendingG {
            pendingG = false
            if chars == "g" { runTrusted("window.scrollTo(0,0)"); return true }
        }
        switch chars {
        case "j": runTrusted("window.scrollBy(0,80)")
        case "k": runTrusted("window.scrollBy(0,-80)")
        case "h": runTrusted("window.scrollBy(-80,0)")
        case "l": runTrusted("window.scrollBy(80,0)")
        case "g": pendingG = true
        case "G": runTrusted("window.scrollTo(0,document.documentElement.scrollHeight)")
        case "/": showSearch()
        case "n": find(backwards: false)
        case "N": find(backwards: true)
        case "f": showHints()
        case "+": webView?.setMagnification((webView?.magnification ?? 1) + 0.1, centeredAt: .zero)
        case "-": webView?.setMagnification(max(0.5, (webView?.magnification ?? 1) - 0.1), centeredAt: .zero)
        case "0": webView?.setMagnification(1, centeredAt: .zero)
        case "i": statusLabel.stringValue = "Externe Bilder bleiben aus Sicherheitsgründen gesperrt"
        case "q": window?.close()
        case "?": showHelp()
        default: return false
        }
        return true
    }

    private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "MailViewer-Tasten"
        alert.informativeText = "j/k/h/l: scrollen · gg/G: Anfang/Ende · Ctrl+d/u: halbe Seite\n/: suchen · n/N: Treffer · f: Link-Hints · +/-/0: Zoom\ni: Bildsperre anzeigen · q: schließen · Esc: abbrechen\nCmd+c/f/w/q: macOS-Befehle"
        alert.addButton(withTitle: "Schließen")
        alert.runModal()
    }
}

@main
private enum Main {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let delegate = MailViewer()
        app.delegate = delegate
        app.run()
    }
}
