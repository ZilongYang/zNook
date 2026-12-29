// Licensed under GPL-3.0. See LICENSE.
//
//  BackgroundAutoplayScript.swift
//  Nook
//
//  A tab opened in the background loads before its view joins a window, so WebKit treats the
//  page as hidden and refuses its audible play() calls with NotAllowedError. Sites such as
//  YouTube ask to play once while loading and never retry, so the video stays paused when the
//  tab is finally shown. This script remembers media whose play() was refused while the page
//  was hidden and retries those calls once the page becomes visible. WebKit still applies the
//  site's Auto-Play choice when the retry runs.
//
//  WebKit also refuses audible video without a user gesture even on a visible page, so the
//  page's own retry can be refused again. The script then asks native to retry the recorded
//  media once through evaluateJavaScript, which carries a gesture; PageSession does so only
//  when the site's Auto-Play choice is Allow All, leaving Stop Media with Sound and Never
//  Auto-Play to WebKit's policy.
//
//  Checked by scripts/tests/BackgroundAutoplayCheck.swift.
//

import WebKit

enum BackgroundAutoplayScript {
    static let handlerName = "nookBackgroundAutoplay"

    static var userScript: WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page)
    }

    static let source = """
    // Nook Background Autoplay
    (() => {
        const Media = window.HTMLMediaElement;
        if (!Media || window.__nookBackgroundAutoplayLoaded) return;
        Object.defineProperty(window, '__nookBackgroundAutoplayLoaded', { value: true });
        const play = Media.prototype.play;
        // A page that starts hidden was loaded in a background tab; a refusal after it is
        // shown still needs native's gesture.
        const startedHidden = document.hidden;
        const isRefusal = error => !error || !error.name || error.name === 'NotAllowedError';
        // Refused while the page was hidden; retried once when the tab is shown.
        const blocked = new Set();
        // Refused again when the tab was shown. WebKit wants a user gesture for audible
        // video; native retries these once inside evaluateJavaScript when the site allows
        // all Auto-Play.
        const refused = new Set();
        let asked = false;

        const askNative = () => {
            if (asked) return;
            asked = true;
            try {
                const handlers = window.webkit && window.webkit.messageHandlers;
                if (handlers && handlers.\(handlerName)) handlers.\(handlerName).postMessage(1);
            } catch (e) {}
        };

        const retry = (el, onRefused) => {
            if (!el.isConnected || !el.paused || el.ended) return;
            let result;
            try {
                result = play.call(el);
            } catch (e) {
                if (onRefused && isRefusal(e)) onRefused();
                return;
            }
            if (result && result.catch) result.catch(e => { if (onRefused && isRefusal(e)) onRefused(); });
        };

        const retryWhenShown = el => retry(el, () => {
            if (document.hidden) { blocked.add(el); return; }
            refused.add(el);
            askNative();
        });

        // Called from native evaluateJavaScript, whose gesture lets audible playback start.
        window.__nookBackgroundAutoplayRetry = () => {
            if (document.hidden) return;
            asked = false;
            const waiting = [...refused];
            refused.clear();
            waiting.forEach(el => retry(el));
        };

        Media.prototype.play = function() {
            const el = this;
            const callHidden = document.hidden;
            const result = play.apply(this, arguments);
            if (result && result.then && (callHidden || startedHidden)) {
                result.then(undefined, error => {
                    // Only WebKit refusing playback is ours to retry. An AbortError from the
                    // page pausing or replacing media is not.
                    if (!isRefusal(error)) return;
                    if (document.hidden) { blocked.add(el); return; }
                    if (!callHidden) { refused.add(el); askNative(); return; }
                    retryWhenShown(el);
                });
            }
            return result;
        };
        document.addEventListener('visibilitychange', () => {
            if (document.hidden) {
                refused.clear();
                return;
            }
            asked = false;
            const waiting = [...blocked];
            blocked.clear();
            waiting.forEach(retryWhenShown);
        });
    })();
    """
}
