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
//  Checked by scripts/tests/BackgroundAutoplayCheck.swift.
//

import WebKit

enum BackgroundAutoplayScript {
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
        const blocked = new Set();
        const retry = el => {
            if (!el.isConnected || !el.paused || el.ended) return;
            try {
                const result = play.call(el);
                if (result && result.catch) result.catch(() => {});
            } catch (e) {}
        };
        Media.prototype.play = function() {
            const el = this;
            const hidden = document.hidden;
            const result = play.apply(this, arguments);
            if (hidden && result && result.then) {
                result.then(undefined, () => {
                    if (document.hidden) blocked.add(el);
                    else retry(el);
                });
            }
            return result;
        };
        document.addEventListener('visibilitychange', () => {
            if (document.hidden) return;
            const waiting = [...blocked];
            blocked.clear();
            waiting.forEach(retry);
        });
    })();
    """
}
