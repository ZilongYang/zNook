// Licensed under GPL-3.0. See LICENSE.
//
//  swiftc Packages/NookWeb/Sources/NookWeb/BackgroundAutoplayScript.swift scripts/tests/BackgroundAutoplayCheck.swift -o /tmp/x && /tmp/x
//
//  A page loaded in a background tab is hidden, so WebKit refuses its audible play() calls.
//  The shipped script remembers those calls and retries them when the page is shown. Runs the
//  real source in a web view with a fake play() and fake document.hidden so the test is quick
//  and needs no audio or network. Also covers the second retry native runs for a page refused
//  even while visible, an aborted retry while media is still resetting, and restoring sound
//  when a page falls back to muted playback after its hidden audible attempt was refused.

import AppKit
import WebKit

@MainActor
final class AssistRecorder: NSObject, WKScriptMessageHandler {
    var messages = 0
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        messages += 1
    }
}

@main
struct BackgroundAutoplayCheck {
    @MainActor static func main() async {
        _ = NSApplication.shared
        let recorder = AssistRecorder()
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(recorder, name: BackgroundAutoplayScript.handlerName)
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
        func waitFor(_ what: String, _ condition: () -> Bool, within seconds: Double = 3) async {
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline {
                if condition() { return }
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
            precondition(condition(), what)
        }
        func settle() async { try? await Task.sleep(nanoseconds: 80_000_000) }

        // Fake hidden page and a play() that rejects while hidden or when a policy blocks it.
        await js("""
            window.fakeHidden = true;
            Object.defineProperty(document, 'hidden', { get: () => window.fakeHidden, configurable: true });
            window.playCalls = 0; window.playing = 0; window.fakePolicy = false; window.fakeErrorName = 'NotAllowedError'; window.delayPlay = false; window.delayed = []; window.abortRetries = 0; window.mutedPlayBlocked = false;
            HTMLMediaElement.prototype.play = function() {
                window.playCalls++;
                if (window.delayPlay) return new Promise((resolve, reject) => window.delayed.push({resolve, reject}));
                if (window.fakeHidden || window.fakePolicy) return Promise.reject(new DOMException('blocked', window.fakeErrorName));
                if (window.abortRetries > 0) { window.abortRetries--; return Promise.reject(new DOMException('aborted', 'AbortError')); }
                if (window.mutedPlayBlocked && this.muted) return Promise.reject(new DOMException('muted', 'NotAllowedError'));
                window.playing++;
                return Promise.resolve();
            };
            window.setHidden = h => { window.fakeHidden = h; document.dispatchEvent(new Event('visibilitychange')); };
            window.makeAudio = () => { const el = document.createElement('audio'); document.body.appendChild(el); return el; };
            window.reset = () => { playCalls = 0; playing = 0; fakePolicy = false; fakeErrorName = 'NotAllowedError'; delayPlay = false; delayed = []; abortRetries = 0; mutedPlayBlocked = false; };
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
        let noAssist = recorder.messages
        precondition(noAssist == 0, "a retry that starts playback asks native for nothing")

        // Several hidden attempts for one element retry once when the page is shown.
        await js("reset(); setHidden(true); el.play(); el.play(); el.play(); return true")
        await settle()
        let three = await js("return playCalls === 3") as? Bool
        precondition(three == true, "three hidden calls")
        await js("setHidden(false)")
        await expect("playing === 1 && playCalls === 4", "duplicate hidden calls retry once")

        // A retry aborted while the page is still resetting its media after the tab is shown
        // must be tried again, not left paused until the site happens to ask again.
        recorder.messages = 0
        await js("reset(); setHidden(true); abortRetries = 1; el.play(); return true")
        await settle()
        await js("setHidden(false); return true")
        await expect("playing === 1 && playCalls === 3", "an aborted visible retry is tried again")
        precondition(recorder.messages == 0, "an abort retry that starts playback asks native for nothing")

        // The abort retry also listens for the media becoming playable, so it does not have
        // to wait for the fallback timer or give up before the media is ready.
        await js("reset(); setHidden(true); abortRetries = 1; el.play(); return true")
        await settle()
        await js("setHidden(false); return true")
        await settle()
        let waitingForReady = await js("return playCalls === 2 && playing === 0") as? Bool
        precondition(waitingForReady == true, "the aborted retry waits before trying again")
        await js("el.dispatchEvent(new Event('canplay')); return true")
        await expect("playing === 1 && playCalls === 3", "a ready event retries the aborted play")

        // A refusal while the page is visible (the site's Auto-Play policy) is not retried.
        await js("reset(); setHidden(false); fakePolicy = true; el.play(); return true")
        await settle()
        await js("setHidden(true); setHidden(false)")
        await settle()
        let policy = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(policy == true, "a visible policy refusal is left alone")
        // The page started hidden in this test, so that refusal is a gesture candidate for
        // native; native skips it for sites whose Auto-Play policy does not allow all.
        precondition(recorder.messages == 1, "a visible refusal on a background-loaded page asks native once")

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

        recorder.messages = 0

        // An abort from the page pausing or replacing media is not an autoplay refusal.
        await js("reset(); setHidden(true); fakeErrorName = 'AbortError'; aborted = makeAudio(); aborted.play(); return true")
        await settle()
        await js("setHidden(false); return true")
        await settle()
        let aborted = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(aborted == true, "an aborted play is not retried")
        precondition(recorder.messages == 0, "an aborted play asks native for nothing")

        // A page that falls back to muted playback after its hidden audible play() was
        // refused is not started silently: native is asked, and only Allow All's native retry
        // restores sound before playing.
        recorder.messages = 0
        await js("reset(); setHidden(true); mutedPlayBlocked = true; window.mutedEl = makeAudio(); mutedEl.play(); return true")
        await settle()
        await js("mutedEl.muted = true; setHidden(false); return true")
        await waitFor("a muted fallback asks native instead of starting silently") { recorder.messages == 1 }
        let stillSilent = await js("return playCalls === 1 && playing === 0 && mutedEl.muted === true") as? Bool
        precondition(stillSilent == true, "the muted fallback waits for native")
        await js("window.__nookBackgroundAutoplayRetry(true); return true")
        await expect("playing === 1 && playCalls === 2 && mutedEl.muted === false", "Allow All's retry restores sound and plays")
        await js("window.__nookBackgroundAutoplayRetry(true); return true")
        await settle()
        let unmutedOnce = await js("return playCalls === 2 && playing === 1") as? Bool
        precondition(unmutedOnce == true, "the muted fallback retry runs only once")

        // Without Allow All's allowSound flag native retry leaves the page's mute alone.
        recorder.messages = 0
        await js("reset(); setHidden(true); mutedPlayBlocked = true; window.mutedEl2 = makeAudio(); mutedEl2.play(); return true")
        await settle()
        await js("mutedEl2.muted = true; setHidden(false); return true")
        await waitFor("a second muted fallback asks native") { recorder.messages == 1 }
        await js("window.__nookBackgroundAutoplayRetry(); return true")
        await settle()
        let stayedMuted = await js("return playing === 0 && mutedEl2.muted === true") as? Bool
        precondition(stayedMuted == true, "native retry without Allow All does not unmute")

        // Showing the page retries, but the retry is refused too (no user gesture for audible
        // video): the script asks native once. Native's retry hook, called from
        // evaluateJavaScript, then starts the media once.
        recorder.messages = 0
        await js("reset(); setHidden(true); el.play(); return true")
        await settle()
        let hiddenOnce = await js("return playCalls === 1 && playing === 0") as? Bool
        precondition(hiddenOnce == true, "hidden play is refused before the assist case")
        await js("fakePolicy = true; setHidden(false); return true")
        await settle()
        await waitFor("native is asked to retry when the page's own retry is refused") { recorder.messages == 1 }
        let stillPaused = await js("return playCalls === 2 && playing === 0") as? Bool
        precondition(stillPaused == true, "showing the page tried once and the refusal is recorded")
        await js("fakePolicy = false; window.__nookBackgroundAutoplayRetry(); return true")
        await expect("playing === 1 && playCalls === 3", "native's retry plays the refused media once")
        await js("window.__nookBackgroundAutoplayRetry(); return true")
        await settle()
        let once = await js("return playCalls === 3 && playing === 1") as? Bool
        precondition(once == true, "native's retry runs only once")

        // A background-loaded page that is already visible when it first asks to play is
        // also refused without a gesture and gets the same native retry.
        recorder.messages = 0
        await js("reset(); el2 = makeAudio(); fakePolicy = true; el2.play(); return true")
        await settle()
        await waitFor("a visible refusal on a background-loaded page asks native") { recorder.messages == 1 }
        await js("fakePolicy = false; window.__nookBackgroundAutoplayRetry(); return true")
        await expect("playing === 1 && playCalls === 2", "native's retry starts a page that was already visible")
        await js("window.__nookBackgroundAutoplayRetry(); return true")
        await settle()
        let onceVisible = await js("return playCalls === 2 && playing === 1") as? Bool
        precondition(onceVisible == true, "native's retry runs once for an already visible page")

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
