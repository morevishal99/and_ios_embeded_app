#import <Foundation/Foundation.h>
#import <Security/Security.h>

NS_ASSUME_NONNULL_BEGIN

@interface MarkOneSSLPinning : NSObject

/// Installs SPKI SHA-256 server-trust pinning on react-native-webview's RNCWebViewImpl
/// (WKNavigationDelegate) without modifying node_modules.
+ (void)installWKWebViewPinning;

/// Returns YES if the host is subject to Mark One certificate pinning.
+ (BOOL)isPinnedHost:(nullable NSString *)host;

/// Returns the allowed SPKI SHA-256 pins (with "sha256/" prefix) for the host, or nil if excluded.
+ (nullable NSSet<NSString *> *)pinnedHashesForHost:(nullable NSString *)host;

/// Evaluates system trust and verifies at least one certificate in the chain matches
/// an allowed SPKI SHA-256 pin for the host. Fails closed on any error or mismatch.
+ (BOOL)evaluateServerTrust:(SecTrustRef)serverTrust forHost:(nullable NSString *)host;

/// Computes "sha256/<base64>" SPKI hash for a single certificate, or nil on failure.
+ (nullable NSString *)spkiSha256ForCertificate:(SecCertificateRef)certificate;

@end

NS_ASSUME_NONNULL_END
