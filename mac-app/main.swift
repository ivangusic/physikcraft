import Cocoa
import UniformTypeIdentifiers
import WebKit

/// Liefert das mitgelieferte e-Labor unter der festen Adresse elabor://app/ aus.
/// Dadurch bleibt der gespeicherte Aufbau (localStorage) auch nach einem Update erhalten.
final class PageHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, url.path == "/e-labor.html",
              let file = Bundle.main.url(forResource: "e-labor", withExtension: "html"),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        task.didReceive(URLResponse(url: url, mimeType: "text/html", expectedContentLength: data.count, textEncodingName: "utf-8"))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    var window: NSWindow!
    var web: WKWebView!
    private var downloads: [ObjectIdentifier: (temp: URL, name: String)] = [:]

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.mainMenu = buildMenu()

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(PageHandler(), forURLScheme: "elabor")
        config.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self

        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: min(1440, screen.width), height: min(900, screen.height - 28)),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "e-Labor"
        window.minSize = NSSize(width: 800, height: 560)
        window.collectionBehavior = .fullScreenPrimary
        window.contentView = web
        window.center()
        window.setFrameAutosaveName("e-Labor")
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
        NSApp.activate(ignoringOtherApps: true)

        web.load(URLRequest(url: URL(string: "elabor://app/e-labor.html")!))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    // MARK: Navigation

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.shouldPerformDownload { return decisionHandler(.download) }
        if let url = action.request.url, ["http", "https", "mailto"].contains(url.scheme) {
            NSWorkspace.shared.open(url)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    // MARK: Speichern (Aufbau, Excel, CSV, Bilder)

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }

    // Erst in einen Zwischenordner laden und danach fragen: Die Seite gibt ihre Daten schon nach 3 s wieder frei.
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) } catch {
            showError(error)
            return completionHandler(nil)
        }
        let temp = dir.appendingPathComponent("download")
        downloads[ObjectIdentifier(download)] = (temp, suggestedFilename)
        completionHandler(temp)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let item = downloads.removeValue(forKey: ObjectIdentifier(download)) else { return }
        chooseTarget(name: item.name) { target in
            defer { try? FileManager.default.removeItem(at: item.temp.deletingLastPathComponent()) }
            guard let target = target else { return }
            do { try Data(contentsOf: item.temp).write(to: target, options: .atomic) } catch { self.showError(error) }
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        if let item = downloads.removeValue(forKey: ObjectIdentifier(download)) {
            try? FileManager.default.removeItem(at: item.temp.deletingLastPathComponent())
        }
        showError(error)
    }

    func chooseTarget(name: String, done: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        if let type = UTType(filenameExtension: (name as NSString).pathExtension) { panel.allowedContentTypes = [type] }
        panel.beginSheetModal(for: window) { done($0 == .OK ? panel.url : nil) }
    }

    func showError(_ error: Error) {
        let alert = NSAlert(error: error)
        alert.messageText = "Die Datei konnte nicht gespeichert werden."
        alert.informativeText = error.localizedDescription
        alert.beginSheetModal(for: window)
    }

    // MARK: Laden

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.allowedContentTypes = [.json]
        panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    // MARK: Menü

    private func buildMenu() -> NSMenu {
        func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
            let top = NSMenuItem(), sub = NSMenu(title: title)
            items.forEach(sub.addItem)
            top.submenu = sub
            return top
        }
        func item(_ title: String, _ action: Selector, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mods
            return i
        }
        let main = NSMenu()
        main.addItem(menu("e-Labor", [
            item("Über e-Labor", #selector(NSApplication.orderFrontStandardAboutPanel(_:))), .separator(),
            item("e-Labor ausblenden", #selector(NSApplication.hide(_:)), "h"),
            item("Andere ausblenden", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item("Alle einblenden", #selector(NSApplication.unhideAllApplications(_:))), .separator(),
            item("e-Labor beenden", #selector(NSApplication.terminate(_:)), "q"),
        ]))
        main.addItem(menu("Bearbeiten", [
            item("Ausschneiden", #selector(NSText.cut(_:)), "x"),
            item("Kopieren", #selector(NSText.copy(_:)), "c"),
            item("Einsetzen", #selector(NSText.paste(_:)), "v"),
            item("Alles auswählen", #selector(NSText.selectAll(_:)), "a"),
        ]))
        main.addItem(menu("Darstellung", [
            item("Vollbild ein/aus", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ]))
        let win = menu("Fenster", [
            item("Im Dock ablegen", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Zoomen", #selector(NSWindow.performZoom(_:))),
            item("Schließen", #selector(NSWindow.performClose(_:)), "w"),
        ])
        main.addItem(win)
        NSApp.windowsMenu = win.submenu
        return main
    }
}

#if SELFTEST
let delegate = SelfTest()
#else
let delegate = AppDelegate()
#endif
let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
