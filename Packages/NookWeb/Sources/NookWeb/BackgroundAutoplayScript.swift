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
//  Two failures show up on real sites. A retry fired while the tab is shown can be aborted
//  by the page still loading or resetting its media (AbortError); letting that end the retry
//  leaves the tab silent until the site happens to try again. And after a hidden audible
//  play() is refused, YouTube may fall back to muted playback. A media element that asked
//  for sound while hidden is remembered, and the native Allow All retry unmutes it and
//  retries it.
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
        const isAbort = error => !!error && error.name === 'AbortError';
        // Refused while the page was hidden; retried once the tab is shown.
        const blocked = new Set();
        // Refused again when the tab was shown, or by a page retry after a hidden refusal:
        // native retries these once inside evaluateJavaScript when the site allows all Auto-Play.
        const refused = new Set();
        // Elements that asked for audible playback before the page muted them. If the page
        // falls back to muted playback after the hidden refusal, Allow All can restore sound.
        const wantsSound = new Set();
        // One pending abort retry per element: a timer and a readiness listener compete, and
        // whichever fires first clears the other.
        const abortRetries = new WeakMap();
        const maxAbortRetries = 4;
        let asked = false;

        const askNative = () => {
            if (asked) return;
            asked = true;
            try {
                const handlers = window.webkit && window.webkit.messageHandlers;
                if (handlers && handlers.\(handlerName)) handlers.\(handlerName).postMessage(1);
            } catch (e) {}
        };

        const rememberSound = el => {
            if (!el.muted && el.volume > 0) wantsSound.add(el);
        };

        const refuseVisible = el => {
            if (document.hidden) { blocked.add(el); return; }
            rememberSound(el);
            refused.add(el);
            askNative();
        };

        const scheduleAbortRetry = (el, onRefused, attempt) => {
            if (attempt >= maxAbortRetries || abortRetries.has(el)) return;
            const fire = () => {
                const pending = abortRetries.get(el);
                if (!pending) return;
                abortRetries.delete(el);
                clearTimeout(pending.timer);
                el.removeEventListener('canplay', pending.onReady);
                el.removeEventListener('loadeddata', pending.onReady);
                if (!el.isConnected || el.ended || !el.paused || el.currentTime > 0) return;
                if (document.hidden) { blocked.add(el); return; }
                retry(el, onRefused, attempt + 1);
            };
            const entry = { timer: setTimeout(fire, 400 * Math.pow(2, attempt)), onReady: fire };
            abortRetries.set(el, entry);
            // Prefer retrying once the media is actually playable; the timer covers streams
            // that never report canplay/loadeddata (or are still at readyState 0).
            if (el.readyState < 2) {
                el.addEventListener('canplay', fire);
                el.addEventListener('loadeddata', fire);
            }
        };

        const retry = (el, onRefused, attempt) => {
            if (!el.isConnected || !el.paused || el.ended || el.currentTime > 0) return;
            let result;
            try {
                result = play.call(el);
            } catch (e) {
                if (onRefused && isRefusal(e)) refuseVisible(el);
                else if (isAbort(e)) scheduleAbortRetry(el, onRefused, attempt || 0);
                return;
            }
            if (result && result.then) {
                result.then(() => {
                    if (!el.muted) wantsSound.delete(el);
                    else if (wantsSound.has(el) && !document.hidden) {
                        refused.add(el);
                        askNative();
                    }
                }, e => {
                    if (onRefused && isRefusal(e)) refuseVisible(el);
                    else if (isAbort(e)) scheduleAbortRetry(el, onRefused, attempt || 0);
                });
            }
        };

        const retryWhenShown = el => {
            // The page muted the media after its audible attempt was refused (YouTube's muted
            // autoplay fallback). Do not start it silently here: ask native, which restores
            // sound only for Allow All and leaves Stop Media with Sound / Never Auto-Play alone.
            if (wantsSound.has(el) && el.muted && el.volume > 0) {
                refused.add(el);
                askNative();
                return;
            }
            retry(el, () => refuseVisible(el), 0);
        };

        // Called from native evaluateJavaScript, whose gesture lets audible playback start.
        // `allowSound` is true only for Allow All sites: it restores sound the page muted after
        // its hidden attempt was refused.
        window.__nookBackgroundAutoplayRetry = allowSound => {
            if (document.hidden) return;
            asked = false;
            if (allowSound) {
                for (const el of [...wantsSound]) {
                    if (!el.isConnected || el.ended) { wantsSound.delete(el); continue; }
                    if (el.muted && el.volume > 0) el.muted = false;
                }
            }
            const waiting = [...refused];
            refused.clear();
            waiting.forEach(el => retry(el, undefined, 0));
        };

        Media.prototype.play = function() {
            const el = this;
            const callHidden = document.hidden;
            // A visible page retry of media it muted after a hidden refusal: ask native so
            // Allow All can restore sound even if the page already started it muted.
            if (!callHidden && startedHidden && wantsSound.has(el) && el.muted && el.volume > 0) {
                refused.add(el);
                askNative();
            }
            const result = play.apply(this, arguments);
            if (result && result.then && (callHidden || startedHidden)) {
                result.then(() => {
                    if (!el.muted) wantsSound.delete(el);
                    else if (wantsSound.has(el) && !document.hidden) {
                        refused.add(el);
                        askNative();
                    }
                }, error => {
                    // Only WebKit refusing playback is ours to retry. An AbortError from the
                    // page pausing or replacing media is not a refusal, unless the tab is now
                    // shown and the page is still loading: retry while it settles.
                    if (!isRefusal(error)) {
                        if (isAbort(error) && startedHidden && !callHidden) {
                            scheduleAbortRetry(el, () => refuseVisible(el), 0);
                        }
                        return;
                    }
                    if (document.hidden) { blocked.add(el); rememberSound(el); return; }
                    rememberSound(el);
                    if (!callHidden) {
                        refused.add(el);
                        askNative();
                        return;
                    }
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
