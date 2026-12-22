// Nur im Testlauf (build.sh --selftest), nicht in der ausgelieferten App.
// Bedient die echte Oberfläche und prüft Speichern, Laden, Export und den Aufbau nach einem Neustart.
#if SELFTEST
import Cocoa
import WebKit

final class SelfTest: AppDelegate {
    private let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["ELABOR_OUT"]!)
    private let second = ProcessInfo.processInfo.environment["ELABOR_RUN"] == "2"
    private var saved: [String] = []

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { Task { @MainActor in await run() } }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail("Seite: \(error)") }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail("Seite: \(error)") }

    override func chooseTarget(name: String, done: @escaping (URL?) -> Void) {
        done(out.appendingPathComponent(name))
        saved.append(name)
    }

    override func showError(_ error: Error) { fail("Speichern: \(error)") }

    override func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        completionHandler([out.appendingPathComponent("e-Labor-Aufbau.json")])
    }

    private func fail(_ text: String) -> Never { print("FEHLER", text); exit(1) }

    @MainActor private func js(_ code: String) async -> String {
        do { return "\(try await web.callAsyncJavaScript(code, contentWorld: .page) ?? "nil")" } catch { fail("\(code): \(error)") }
    }

    @MainActor private func wait(_ what: String, _ seconds: Double = 15, _ ok: () async -> Bool) async {
        for _ in 0..<Int(seconds * 5) {
            if await ok() { return print("OK", what) }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        fail("Zeitüberschreitung: \(what)")
    }

    @MainActor private func shot(_ name: String) async {
        guard let image = try? await web.takeSnapshot(configuration: nil), let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { fail("Bildschirmfoto") }
        try? png.write(to: out.appendingPathComponent(name))
    }

    @MainActor private func click(_ selector: String) async { _ = await js("document.querySelector(\"\(selector)\").click(); return 1") }

    @MainActor private func run() async {
        print("macOS", ProcessInfo.processInfo.operatingSystemVersionString, await js("return navigator.userAgent"))
        let count = "return S.devs.length + S.parts.length + S.cables.length"
        if second {
            let old = (try? String(contentsOf: out.appendingPathComponent("anzahl.txt"), encoding: .utf8)) ?? "?"
            let now = await js(count)
            if now != old { fail("Aufbau nach Neustart: \(now) statt \(old)") }
            print("OK Aufbau nach Neustart erhalten")
            return NSApp.terminate(nil)
        }

        _ = await js("window.fehler = []; addEventListener('error', e => fehler.push(e.message)); return 1")
        // Alle Experimente laden und kurz laufen lassen
        let n = await js("for (const e of EXPS) { curExp = e; loadExp(e); await new Promise(r => setTimeout(r, 60)); } return EXPS.length")
        if await js("return fehler.join('; ')") != "" { fail(await js("return fehler.join('; ')")) }
        print("OK Experimente geladen:", n)

        _ = await js("const e = EXPS.find(x => x.id === 'rc'); curExp = e; loadExp(e); return 1")
        let before = await js(count)
        await click("[data-c=savef]")
        await wait("Aufbau speichern") { saved.contains("e-Labor-Aufbau.json") }
        await click("[data-c=clear]")
        await wait("Tisch abräumen") { await js(count) != before }
        await click("[data-c=loadf]")
        await wait("Aufbau laden") { await js(count) == before }

        await click("[data-tab=schem]")
        await click("[data-c=draw]")
        await click("[data-c=png]")
        await wait("Schaltskizze als Bild") { saved.contains("Schaltskizze.png") }
        await shot("skizze.png")

        await click("[data-tab=own]")
        _ = await js("own.rows = [['0,1','1'],['0,2','2'],['0,3','3']]; ownPanel(document.querySelector('#panel')); return 1")
        await click("[data-c=oxlsx]")
        await wait("Excel-Tabelle") { saved.contains { $0.hasSuffix(".xlsx") } }
        await click("[data-c=oimg]")
        await wait("Diagramm als Bild") { saved.filter { $0.hasSuffix(".png") }.count == 2 }

        await click("[data-tab=exp]")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await shot("fenster.png")
        try? (await js(count)).write(to: out.appendingPathComponent("anzahl.txt"), atomically: true, encoding: .utf8)
        if await js("return fehler.join('; ')") != "" { fail(await js("return fehler.join('; ')")) }
        NSApp.terminate(nil)
    }
}
#endif
