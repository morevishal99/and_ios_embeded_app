package com.markone.app;

import androidx.annotation.NonNull;
import com.facebook.react.bridge.Promise;
import com.facebook.react.bridge.ReactApplicationContext;
import com.facebook.react.bridge.ReactContextBaseJavaModule;
import com.facebook.react.bridge.ReactMethod;

public class RootCheckModule extends ReactContextBaseJavaModule {
    public RootCheckModule(ReactApplicationContext reactContext) {
        super(reactContext);
    }

    @NonNull
    @Override
    public String getName() {
        return "RootCheck";
    }

    @ReactMethod
    public void isDeviceRooted(Promise promise) {
        try {
            boolean rooted = RootCheck.isDeviceRooted(getReactApplicationContext());
            promise.resolve(rooted);
        } catch (Throwable t) {
            promise.reject("ROOT_CHECK_FAILED", t.getMessage(), t);
        }
    }
}
