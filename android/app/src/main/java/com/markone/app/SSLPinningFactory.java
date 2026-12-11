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
        if (!BuildConfig.DEBUG && RootCheck.isNativeIntegrityCompromised()) {
            throw new SecurityException("Runtime integrity check failed.");
        }

        CertificatePinner certificatePinner = new CertificatePinner.Builder()
            .add("*.markytics.ai", "sha256/VarLalTEth1Vd0ZtI9pp74OvBdP01TcygLpCO8kPEio=")
            .add("*.markytics.ai", "sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=")
            .add("*.markytics.ai", "sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=")
            .add("*.markytics.com", "sha256/5RrJIaR9A3y+3eIgAEtuHkNdn3fn0R7DPxfGXvXSUNA=")
            .add("*.markytics.com", "sha256/kIdp6NNEd8wsugYyyIYFsi1ylMCED3hZbSR8ZFsa/A4=")
            .add("*.markytics.com", "sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=")
            .add("*.markytics.com", "sha256/F/NkYgHn7p9MvP7tYXl/9Cp/po1cMLCsEa5APxiKJkA=")
            .add("*.markytics.com", "sha256/s/tdAOmUzd8syaTuqfgGvFcn6DzA5Cmb+Vby1ST+U3Y=")
            .add("*.markytics.com", "sha256/sCkq5UWXjg+7mKu9lMhhYF5bGLsy7VI/UNW3tccdR7w=")
            .add("*.markytics.com", "sha256/diGVwiVYbubAI3RW4hB9xU8e/CH2GnkuvVFZE8zmgzI=")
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
