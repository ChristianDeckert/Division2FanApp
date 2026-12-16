import OSLog
import SwiftUI
import WebKit

struct MapScreen: View {
    static let mapURL = URL(string: "https://division2map.com")!

    @State private var phase: WebPagePhase = .loading
    @State private var reloadID = UUID()

    var body: some View {
        ZStack {
            Color.hudPanel.ignoresSafeArea()
            WebPageView(url: Self.mapURL, phase: $phase)
                .id(reloadID)
                .opacity(phase == .loaded ? 1 : 0)
            switch phase {
            case .loading:
                ProgressView {
                    Text("Loading map")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                }
                .tint(Color.shdOrange)
            case let .failed(message):
                ContentUnavailableView {
                    Label { Text("Map unavailable") } icon: { Image(systemName: "map") }
                        .font(.hudTitle)
                } description: {
                    Text(verbatim: message)
                        .font(.hudLabel)
                } actions: {
                    Button {
                        phase = .loading
                        reloadID = UUID()
                    } label: {
                        Text("Try again")
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)
                    Link(destination: Self.mapURL) {
                        Text("Open in Safari")
                    }
                }
            case .loaded:
                EmptyView()
            }
        }
        .navigationTitle(Text("Map of Washington DC"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Map of Washington DC")
                    .font(.hudHeadline)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.hudTextPrimary)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Link(destination: Self.mapURL) {
                    Label { Text("Open in Safari") } icon: { Image(systemName: "safari") }
                }
            }
        }
        .hudNavigationBar()
    }
}

enum WebPagePhase: Equatable {
    case loading
    case loaded
    case failed(String)
}

private struct WebPageView: UIViewRepresentable {
    let url: URL
    @Binding var phase: WebPagePhase

    func makeCoordinator() -> Coordinator {
        Coordinator(phase: $phase)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.phase = $phase
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var phase: Binding<WebPagePhase>
        private let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "map")

        init(phase: Binding<WebPagePhase>) {
            self.phase = phase
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            phase.wrappedValue = .loaded
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            fail(error.localizedDescription, error: error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: any Error) {
            fail(error.localizedDescription, error: error)
        }

        private func fail(_ message: String, error: (any Error)?) {
            if let error = error as NSError? {
                // -999: a newer navigation replaced this one. WebKit 102: our own policy cancel
                // below, which already reported the precise HTTP failure.
                if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return }
                if error.domain == "WebKitErrorDomain", error.code == 102 { return }
            }
            // Once the map is up, a failing link inside the site keeps the map on screen.
            guard phase.wrappedValue != .loaded else {
                logger.error("Map navigation failed after load: \(message, privacy: .public)")
                return
            }
            phase.wrappedValue = .failed(message)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async
            -> WKNavigationResponsePolicy {
            if let response = navigationResponse.response as? HTTPURLResponse,
               navigationResponse.isForMainFrame, response.statusCode >= 400 {
                fail(HTTPURLResponse.localizedString(forStatusCode: response.statusCode), error: nil)
                return .cancel
            }
            return .allow
        }
    }
}
