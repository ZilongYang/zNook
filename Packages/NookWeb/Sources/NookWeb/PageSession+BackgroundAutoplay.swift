// Licensed under GPL-3.0. See LICENSE.
//
//  PageSession+BackgroundAutoplay.swift
//  Nook
//
//  Native side of BackgroundAutoplayScript. A background tab's page can ask for one more
//  play() retry after its own visibilitychange retry was refused or aborted: WebKit requires
//  a user gesture for audible video even on a visible page, and evaluateJavaScript runs with
//  one. Only sites set to Allow All Auto-Play get the assisted retry; Stop Media with Sound
//  and Never Auto-Play are left to the policy WebKit enforces. The true argument also lets the
//  script restore sound on media the page muted after its hidden autoplay was refused.
//

import NookSettings
import WebKit

extension PageSession {
    func retryBackgroundAutoplay(_ message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let webView = message.webView,
              let host = webView.url?.host ?? message.frameInfo.securityOrigin.host ?? url.host,
              controller?.settings.autoplay(for: host).allowsBackgroundAutoplayRetry == true
        else { return }
        webView.evaluateJavaScript("window.__nookBackgroundAutoplayRetry && window.__nookBackgroundAutoplayRetry(true)") { _, _ in }
    }
}
