package com.markone.app;

import com.facebook.react.modules.network.OkHttpClientFactory;
import com.facebook.react.modules.network.OkHttpClientProvider;
import com.facebook.react.modules.network.ReactCookieJarContainer;
import java.util.Collections;
import okhttp3.CertificatePinner;
import okhttp3.ConnectionSpec;
import okhttp3.OkHttpClient;
import okhttp3.TlsVersion;

public class SSLPinningFactory implements OkHttpClientFactory {
    @Override
    public OkHttpClient createNewNetworkModuleClient() {
        CertificatePinner certificatePinner = new CertificatePinner.Builder()
            .add("*.markytics.ai", "sha256/VarLalTEth1Vd0ZtI9pp74OvBdP01TcygLpCO8kPEio=")
            .add("*.markytics.ai", "sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=")
            .add("*.markytics.ai", "sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=")
            .add("markone.markytics.com", "sha256/5RrJIaR9A3y+3eIgAEtuHkNdn3fn0R7DPxfGXvXSUNA=")
            .add("markone.markytics.com", "sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=")
            .add("markone.markytics.com", "sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=")
            .build();

        ConnectionSpec tlsSpec = new ConnectionSpec.Builder(ConnectionSpec.MODERN_TLS)
            .tlsVersions(TlsVersion.TLS_1_3, TlsVersion.TLS_1_2)
            .build();

        return OkHttpClientProvider.createClientBuilder()
            .certificatePinner(certificatePinner)
            .connectionSpecs(Collections.singletonList(tlsSpec))
            .cookieJar(new ReactCookieJarContainer())
            .build();
    }
}
