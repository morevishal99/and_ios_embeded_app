#import "SSLPinning.h"

#import <CommonCrypto/CommonDigest.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>

static NSString *const kMarkOnePinExpiryReference = @"2027-12-31";

// ASN.1 SubjectPublicKeyInfo (SPKI) prefixes for raw key bytes returned by SecKeyCopyExternalRepresentation.
static const unsigned char kRsa2048Asn1Header[] = {
    0x30, 0x82, 0x01, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86,
    0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0F, 0x00
};

static const unsigned char kRsa4096Asn1Header[] = {
    0x30, 0x82, 0x02, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86,
    0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0F, 0x00
};

static const unsigned char kEcDsaSecp256r1Asn1Header[] = {
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02,
    0x01, 0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03,
    0x42, 0x00
};

static const unsigned char kEcDsaSecp384r1Asn1Header[] = {
    0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02,
    0x01, 0x06, 0x05, 0x2B, 0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00
};

static IMP gOriginalWebViewAuthChallengeIMP = NULL;

@implementation MarkOneSSLPinning

+ (BOOL)isPinnedHost:(nullable NSString *)host {
  return [self pinnedHashesForHost:host] != nil;
}

+ (nullable NSSet<NSString *> *)pinnedHashesForHost:(nullable NSString *)host {
  if (host.length == 0) {
    return nil;
  }
  (void)kMarkOnePinExpiryReference;

  NSString *normalized = [host lowercaseString];
  if ([normalized hasSuffix:@"."]) {
    normalized = [normalized substringToIndex:normalized.length - 1];
  }

  // Primary UAT & API domains: *.markytics.ai
  if ([normalized isEqualToString:@"markytics.ai"] || [normalized hasSuffix:@".markytics.ai"]) {
    static NSSet<NSString *> *aiPins = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      aiPins = [NSSet setWithObjects:
          @"sha256/VarLalTEth1Vd0ZtI9pp74OvBdP01TcygLpCO8kPEio=", // Leaf CN=markytics.ai
          @"sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=", // Backup: GTS WE1
          @"sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=", // Backup: GTS Root R4
          nil];
    });
    return aiPins;
  }

  // Production & client domains: *.markytics.com (Cloudflare/GTS + Let's Encrypt/ISRG)
  if ([normalized isEqualToString:@"markytics.com"] || [normalized hasSuffix:@".markytics.com"]) {
    static NSSet<NSString *> *prodPins = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      prodPins = [NSSet setWithObjects:
          @"sha256/5RrJIaR9A3y+3eIgAEtuHkNdn3fn0R7DPxfGXvXSUNA=", // Leaf CN=markytics.com
          @"sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=", // Backup: GTS WE1
          @"sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=", // Backup: GTS Root R4
          @"sha256/F/NkYgHn7p9MvP7tYXl/9Cp/po1cMLCsEa5APxiKJkA=", // Leaf CN=auxilo.markytics.com
          @"sha256/s/tdAOmUzd8syaTuqfgGvFcn6DzA5Cmb+Vby1ST+U3Y=", // Let's Encrypt YE2
          @"sha256/sCkq5UWXjg+7mKu9lMhhYF5bGLsy7VI/UNW3tccdR7w=", // ISRG Root YE
          @"sha256/diGVwiVYbubAI3RW4hB9xU8e/CH2GnkuvVFZE8zmgzI=", // ISRG Root X2
          nil];
    });
    return prodPins;
  }

  // Microsoft OAuth and unrelated external domains are excluded from custom pinning.
  return nil;
}

+ (nullable NSData *)spkiHeaderForKey:(SecKeyRef)publicKey {
  NSDictionary *attributes = (__bridge_transfer NSDictionary *)SecKeyCopyAttributes(publicKey);
  if (!attributes) {
    return nil;
  }

  NSString *keyType = attributes[(__bridge NSString *)kSecAttrKeyType];
  NSNumber *keySize = attributes[(__bridge NSString *)kSecAttrKeySizeInBits];
  if (!keyType || !keySize) {
    return nil;
  }

  NSInteger bits = [keySize integerValue];
  if ([keyType isEqualToString:(__bridge NSString *)kSecAttrKeyTypeECSECPrimeRandom]) {
    if (bits == 256) {
      return [NSData dataWithBytes:kEcDsaSecp256r1Asn1Header length:sizeof(kEcDsaSecp256r1Asn1Header)];
    }
    if (bits == 384) {
      return [NSData dataWithBytes:kEcDsaSecp384r1Asn1Header length:sizeof(kEcDsaSecp384r1Asn1Header)];
    }
  } else if ([keyType isEqualToString:(__bridge NSString *)kSecAttrKeyTypeRSA]) {
    if (bits == 2048) {
      return [NSData dataWithBytes:kRsa2048Asn1Header length:sizeof(kRsa2048Asn1Header)];
    }
    if (bits == 4096) {
      return [NSData dataWithBytes:kRsa4096Asn1Header length:sizeof(kRsa4096Asn1Header)];
    }
  }

  return nil;
}

+ (nullable NSString *)spkiSha256ForCertificate:(SecCertificateRef)certificate {
  if (certificate == NULL) {
    return nil;
  }

  SecKeyRef publicKey = SecCertificateCopyKey(certificate);
  if (publicKey == NULL) {
    return nil;
  }

  NSData *spkiHeader = [self spkiHeaderForKey:publicKey];
  CFErrorRef keyError = NULL;
  NSData *rawKeyData = (__bridge_transfer NSData *)SecKeyCopyExternalRepresentation(publicKey, &keyError);
  CFRelease(publicKey);

  if (keyError != NULL) {
    CFRelease(keyError);
    return nil;
  }
  if (!spkiHeader || !rawKeyData) {
    return nil;
  }

  NSMutableData *spkiData = [NSMutableData dataWithCapacity:spkiHeader.length + rawKeyData.length];
  [spkiData appendData:spkiHeader];
  [spkiData appendData:rawKeyData];

  unsigned char digest[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(spkiData.bytes, (CC_LONG)spkiData.length, digest);
  NSData *hashData = [NSData dataWithBytes:digest length:CC_SHA256_DIGEST_LENGTH];
  return [@"sha256/" stringByAppendingString:[hashData base64EncodedStringWithOptions:0]];
}

+ (BOOL)evaluateServerTrust:(SecTrustRef)serverTrust forHost:(nullable NSString *)host {
  if (serverTrust == NULL || host.length == 0) {
    return NO;
  }

  NSSet<NSString *> *expectedPins = [self pinnedHashesForHost:host];
  if (expectedPins.count == 0) {
    return NO;
  }

  // Enforce standard SSL hostname + chain trust evaluation first (fail closed).
  SecPolicyRef sslPolicy = SecPolicyCreateSSL(true, (__bridge CFStringRef)host);
  if (sslPolicy == NULL) {
    return NO;
  }
  OSStatus policyStatus = SecTrustSetPolicies(serverTrust, sslPolicy);
  CFRelease(sslPolicy);
  if (policyStatus != errSecSuccess) {
    return NO;
  }

  CFErrorRef trustError = NULL;
  BOOL isSystemTrusted = SecTrustEvaluateWithError(serverTrust, &trustError);
  if (trustError != NULL) {
    CFRelease(trustError);
  }
  if (!isSystemTrusted) {
    return NO;
  }

  // Verify at least one certificate in the evaluated chain matches a pinned SPKI SHA-256 hash.
  // Even if a user trusts a custom/Burp CA in iOS Settings, its chain will not match these pins.
  NSArray *certChain = (__bridge_transfer NSArray *)SecTrustCopyCertificateChain(serverTrust);
  if (certChain.count == 0) {
    return NO;
  }

  for (id certObj in certChain) {
    SecCertificateRef cert = (__bridge SecCertificateRef)certObj;
    NSString *pin = [self spkiSha256ForCertificate:cert];
    if (pin != nil && [expectedPins containsObject:pin]) {
      return YES;
    }
  }

  return NO;
}

static void markOne_swizzledWebViewAuthChallenge(
    id self,
    SEL _cmd,
    WKWebView *webView,
    NSURLAuthenticationChallenge *challenge,
    void (^completionHandler)(NSURLSessionAuthChallengeDisposition disposition,
                              NSURLCredential *_Nullable credential)) {
  NSURLProtectionSpace *protectionSpace = challenge.protectionSpace;
  NSString *authMethod = protectionSpace.authenticationMethod;
  NSString *host = protectionSpace.host;

  if ([authMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
      [MarkOneSSLPinning isPinnedHost:host]) {
    SecTrustRef serverTrust = protectionSpace.serverTrust;
    if (serverTrust != NULL && [MarkOneSSLPinning evaluateServerTrust:serverTrust forHost:host]) {
      NSURLCredential *credential = [NSURLCredential credentialForTrust:serverTrust];
      completionHandler(NSURLSessionAuthChallengeUseCredential, credential);
    } else {
      completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
    }
    return;
  }

  if (gOriginalWebViewAuthChallengeIMP != NULL) {
    typedef void (*AuthChallengeFn)(
        id, SEL, WKWebView *, NSURLAuthenticationChallenge *,
        void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *_Nullable));
    ((AuthChallengeFn)gOriginalWebViewAuthChallengeIMP)(
        self, _cmd, webView, challenge, completionHandler);
  } else {
    completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
  }
}

+ (void)installWKWebViewPinning {
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    Class webViewImplClass = NSClassFromString(@"RNCWebViewImpl");
    if (webViewImplClass == Nil) {
      return;
    }

    SEL targetSelector = @selector(webView:didReceiveAuthenticationChallenge:completionHandler:);
    Method originalMethod = class_getInstanceMethod(webViewImplClass, targetSelector);
    if (originalMethod == NULL) {
      return;
    }

    gOriginalWebViewAuthChallengeIMP = method_setImplementation(
        originalMethod, (IMP)markOne_swizzledWebViewAuthChallenge);
  });
}

@end
