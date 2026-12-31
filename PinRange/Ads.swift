import SwiftUI
import UIKit
import AppTrackingTransparency
import GoogleMobileAds

// ─────────────────────────────────────────────────────────────────────────────
// AdMob — live IDs from hosungna.cpa@gmail.com / pub-2947983745736162
// (AdMob app "PinRange iOS", banner "PinRange iOS Banner").
// Info.plist GADApplicationIdentifier must match AdMobIDs.appID.
// ─────────────────────────────────────────────────────────────────────────────
enum AdMobIDs {
    static let appID = "ca-app-pub-2947983745736162~8345465549"
    static let bannerUnitID = "ca-app-pub-2947983745736162/6093184213"
}

/// Requests App Tracking Transparency authorization, then initializes the Google Mobile Ads SDK.
/// The banner is only loaded after this flow finishes (so personalized ads are never requested
/// before the user has answered the ATT prompt).
final class AdsManager: ObservableObject {
    @Published var isReady = false
    private var didStart = false

    func start() {
        guard !didStart else { return }
        didStart = true
        ATTrackingManager.requestTrackingAuthorization { [weak self] _ in
            DispatchQueue.main.async {
                MobileAds.shared.start()
                self?.isReady = true
            }
        }
    }
}

/// SwiftUI wrapper around the Google Mobile Ads `BannerView` (GADBannerView).
struct BannerAdView: UIViewRepresentable {
    let adSize: AdSize
    let adUnitID: String

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?.rootViewController
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            // Banner loaded.
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            // No fill, offline, or placeholder ad unit: keep the rest of the screen usable.
        }
    }
}

/// Bottom anchored adaptive banner used as the app's banner slot.
struct BannerAdContainer: View {
    let adUnitID: String
    var background: Color = Palette.pin.bg

    var body: some View {
        let adSize = largeAnchoredAdaptiveBanner(width: UIScreen.main.bounds.width)
        BannerAdView(adSize: adSize, adUnitID: adUnitID)
            .frame(width: adSize.size.width, height: adSize.size.height)
            .frame(maxWidth: .infinity)
            .background(background)
    }
}
