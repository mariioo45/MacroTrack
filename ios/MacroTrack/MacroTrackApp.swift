import SwiftUI
import WebKit
import UserNotifications

@main
struct MacroTrackApp: App {
    var body: some Scene {
        WindowGroup {
            WebView()
                .ignoresSafeArea()
                .background(Color(UIColor.systemGroupedBackground))
                .onOpenURL { url in Bridge.open(url) }
        }
    }
}

/// Pasa a la página los enlaces macrotrack://… (por ejemplo, desde la app Atajos).
/// Si la página aún no ha cargado, los guarda y los entrega al terminar.
final class Bridge {
    static weak var webView: WKWebView?
    static var loaded = false
    static var pending: [String] = []

    static func open(_ url: URL) {
        pending.append(url.absoluteString)
        flush()
    }

    static func flush() {
        guard loaded, let wv = webView else { return }
        for s in pending {
            if let d = try? JSONEncoder().encode(s), let lit = String(data: d, encoding: .utf8) {
                wv.evaluateJavaScript("window.__openURL && window.__openURL(\(lit));", completionHandler: nil)
            }
        }
        pending.removeAll()
    }
}

/// Carga la app web empaquetada (carpeta docs/) y le da acceso a funciones nativas:
/// guardado en archivo, compartir copia, vibración, recordatorios y Apple Salud.
struct WebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let ucc = config.userContentController
        for name in ["save", "share", "haptic", "notify", "health"] {
            ucc.add(context.coordinator, name: name)
        }

        // Inyecta los datos guardados antes de que arranque la página
        if let saved = Storage.read(),
           let encoded = try? JSONEncoder().encode(saved),
           let literal = String(data: encoded, encoding: .utf8) {
            ucc.addUserScript(WKUserScript(source: "window.__NATIVE_DATA = \(literal);",
                                           injectionTime: .atDocumentStart,
                                           forMainFrameOnly: true))
        }

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.isOpaque = false
        wv.backgroundColor = .systemGroupedBackground
        wv.scrollView.backgroundColor = .systemGroupedBackground
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.allowsBackForwardNavigationGestures = false
        wv.allowsLinkPreview = false
        context.coordinator.webView = wv
        wv.navigationDelegate = context.coordinator
        Bridge.webView = wv

        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "docs") {
            wv.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        weak var webView: WKWebView?

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Bridge.loaded = true
            Bridge.flush()
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            let text = message.body as? String ?? ""
            switch message.name {
            case "save":
                Storage.write(text)
            case "share":
                share(text)
            case "haptic":
                Haptics.play(text)
            case "notify":
                Reminders.schedule(text)
            case "health":
                handleHealth(text)
            default:
                break
            }
        }

        // MARK: Apple Salud
        private func handleHealth(_ text: String) {
            guard let data = text.data(using: .utf8),
                  let cmd = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let id = cmd["id"] as? String else { return }
            let action = cmd["action"] as? String ?? ""
            if action == "auth" {
                Health.requestAuth { ok, err in
                    var r: [String: Any] = ["ok": ok]
                    if let err = err { r["error"] = err }
                    self.reply(id, r)
                }
            } else if action == "diag" {
                reply(id, Health.diagnose())
            } else if action == "day", let date = cmd["date"] as? String {
                Health.readDay(date) { r in self.reply(id, r) }
            } else {
                reply(id, ["error": "Orden desconocida"])
            }
        }

        private func reply(_ id: String, _ obj: [String: Any]) {
            DispatchQueue.main.async {
                guard let data = try? JSONSerialization.data(withJSONObject: obj),
                      let json = String(data: data, encoding: .utf8) else { return }
                self.webView?.evaluateJavaScript("window.__healthCB(\"\(id)\", \(json));", completionHandler: nil)
            }
        }

        // MARK: Compartir copia de seguridad
        private func share(_ text: String) {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            let name = "macrotrack-\(formatter.string(from: Date())).json"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            do { try text.write(to: url, atomically: true, encoding: .utf8) } catch { return }

            let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            guard let scene = UIApplication.shared.connectedScenes
                    .compactMap({ $0 as? UIWindowScene }).first,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
                    ?? scene.windows.first?.rootViewController else { return }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            if let pop = vc.popoverPresentationController {
                pop.sourceView = top.view
                pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
            }
            top.present(vc, animated: true)
        }
    }
}

// MARK: - Almacenamiento en Documentos
enum Storage {
    static var fileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("macrotrack-data.json")
    }
    static func read() -> String? { try? String(contentsOf: fileURL, encoding: .utf8) }
    static func write(_ text: String) { try? text.write(to: fileURL, atomically: true, encoding: .utf8) }
}

// MARK: - Vibración
enum Haptics {
    static func play(_ kind: String) {
        switch kind {
        case "success": UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "warn": UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "select": UISelectionFeedbackGenerator().selectionChanged()
        default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

// MARK: - Recordatorios locales
enum Reminders {
    /// text = JSON [{id, hour, minute, weekday?, title, body}]  (weekday: 1 = domingo)
    static func schedule(_ text: String) {
        let center = UNUserNotificationCenter.current()
        let items = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [[String: Any]] ?? []
        center.removeAllPendingNotificationRequests()
        guard !items.isEmpty else { return }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            for item in items {
                var dc = DateComponents()
                dc.hour = (item["hour"] as? NSNumber)?.intValue
                dc.minute = (item["minute"] as? NSNumber)?.intValue
                if let wd = (item["weekday"] as? NSNumber)?.intValue { dc.weekday = wd }
                let content = UNMutableNotificationContent()
                content.title = item["title"] as? String ?? "MacroTrack"
                content.body = item["body"] as? String ?? ""
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                let id = item["id"] as? String ?? UUID().uuidString
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }
}
