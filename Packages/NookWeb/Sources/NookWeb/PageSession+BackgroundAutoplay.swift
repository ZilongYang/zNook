// Licensed under GPL-3.0. See LICENSE.
//
//  PageSession+BackgroundAutoplay.swift
//  Nook
//
//  Native side of BackgroundAutoplayScript. A background tab's page can ask for one more
//  play() retry after its own visibilitychange retry was refused: WebKit requires a user
//  gesture for audible video even on a visible page, and evaluateJavaScript runs with one.
//  Only sites set to Allow All Auto-Play get the assisted retry; Stop Media with Sound and
//  Never Auto-Play are left to the policy WebKit enforces.
//

import NookSettings
import WebKit

extension PageSession {
    func retryBackgroundAutoplay(_ message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let webView = message.webView,
              webView.window != nil,
              let host = webView.url?.host ?? url.host,
              controller?.settings.autoplay(for: host).allowsBackgroundAutoplayRetry == true
        else { return }
        webView.evaluateJavaScript("window.__nookBackgroundAutoplayRetry && window.__nookBackgroundAutoplayRetry()") { _, _ in }
    }
}
