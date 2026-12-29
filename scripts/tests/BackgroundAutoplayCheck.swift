// Licensed under GPL-3.0. See LICENSE.
//
//  swiftc Packages/NookWeb/Sources/NookWeb/BackgroundAutoplayScript.swift scripts/tests/BackgroundAutoplayCheck.swift -o /tmp/x && /tmp/x
//
//  A page loaded in a background tab is hidden, so WebKit refuses its audible play() calls.
//  The shipped script remembers those calls and retries them when the page is shown. Runs the
//  real source in a web view with a fake play() and fake document.hidden so the test is quick
//  and needs no audio or network.

import AppKit
import WebKit

@main
struct BackgroundAutoplayCheck {
    @MainActor static func main() async {
        _ = NSApplication.shared
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 400, height: 300), configuration: config)
        // An off-screen window keeps the web view running without taking focus.
        let window = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: 400, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = web
        window.orderBack(nil)

        let loaded = Loaded()
        web.navigationDelegate = loaded
        await loaded.load("<html><body></body></html>", in: web)

        func js(_ source: String) async -> Any? {
            do { return try await web.evaluateJavaScript("(() => { \(source) })()") }
            catch { preconditionFailure("\(source): \(error)") }
        }
        func holds(_ condition: String, within seconds: Double = 3) async -> Bool {
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline {
                if await js("return !!(\(condition))") as? Bool == true { return true }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            return false
        }
        func expect(_ condition: String, _ what: String) async {
            if await holds(condition) { return }
            let state = await js("return JSON.stringify({playCalls, playing, fakeHidden, fakePolicy, delayPlay})") ?? ""
            preconditionFailure("\(what): \(state)")
        }
        func settle() async { try? await Task.sleep(nanoseconds: 80_000_000) }

        // Fake hidden page and a play() that rejects while hidden or when a policy blocks it.
        await js("""
            window.fakeHidden = true;
            Object.defineProperty(document, 'hidden', { get: () => window.fakeHidden, configurable: true });
            window.playCalls = 0; window.playing = 0; window.fakePolicy = false; window.delayPlay = false; window.delayed = [];
            HTMLMediaElement.prototype.play = function() {
                window.playCalls++;
                if (window.delayPlay) return new Promise((resolve, reject) => window.delayed.push({resolve, reject}));
                if (window.fakeHidden || window.fakePolicy) return Promise.reject(new DOMException('blocked', 'NotAllowedError'));
                window.playing++;
                return Promise.resolve();
            };
            window.setHidden = h => { window.fakeHidden = h; document.dispatchEvent(new Event('visibilitychange')); };
            window.makeAudio = () => { const el = document.createElement('audio'); document.body.appendChild(el); return el; };
            window.reset = () => { playCalls = 0; playing = 0; fakePolicy = false; delayPlay = false; delayed = []; };
            """)

        // Install the shipped script; a second install must be ignored.
        _ = await js(BackgroundAutoplayScript.source)
        _ = await js(BackgroundAutoplayScript.source)
        let installed = await js("return window.__nookBackgroundAutoplayLoaded === true && typeof HTMLMediaElement.prototype.play === 'function'") as? Bool
        precondition(installed == true, "script installs")

        // Hidden play is refused; showing the page retries it once.
        await js("window.el = makeAudio(); el.play(); return true")
        await settle()
        let refused = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(refused == true, "hidden play is refused")
        await js("setHidden(false)")
        await expect("playing === 1 && playCalls === 2", "showing the page retries the refused play once")

        // Several hidden attempts for one element retry once when the page is shown.
        await js("reset(); setHidden(true); el.play(); el.play(); el.play(); return true")
        await settle()
        let three = await js("return playCalls === 3") as? Bool
        precondition(three == true, "three hidden calls")
        await js("setHidden(false)")
        await expect("playing === 1 && playCalls === 4", "duplicate hidden calls retry once")

        // A refusal while the page is visible (the site's Auto-Play policy) is not retried.
        await js("reset(); setHidden(false); fakePolicy = true; el.play(); return true")
        await settle()
        await js("setHidden(true); setHidden(false)")
        await settle()
        let policy = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(policy == true, "a visible policy refusal is left alone")

        // A rejection that arrives after the page became visible is retried at once.
        await js("reset(); setHidden(true); delayPlay = true; el.play(); return true")
        await settle()
        let pending = await js("return playCalls === 1 && delayed.length === 1") as? Bool
        precondition(pending == true, "delayed play promise")
        await js("delayPlay = false; setHidden(false); delayed[0].reject(new DOMException('blocked', 'NotAllowedError')); return true")
        await expect("playing === 1 && playCalls === 2", "a late rejection retries once the page is visible")

        // An element that left the document is not retried.
        await js("reset(); setHidden(true); window.gone = makeAudio(); gone.play(); return true")
        await settle()
        await js("gone.remove(); setHidden(false)")
        await settle()
        let gone = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(gone == true, "a disconnected element is not retried")

        // A visible play still passes straight through.
        await js("reset(); setHidden(false); el.play(); return true")
        await expect("playing === 1 && playCalls === 1", "a visible play works as before")

        print("BackgroundAutoplayCheck passed")
        exit(0)
    }
}

@MainActor
final class Loaded: NSObject, WKNavigationDelegate {
    private var continuation: CheckedContinuation<Void, Never>?

    func load(_ html: String, in web: WKWebView) async {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            web.loadHTMLString(html, baseURL: URL(string: "https://example.test/"))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        continuation?.resume()
        continuation = nil
    }
}
