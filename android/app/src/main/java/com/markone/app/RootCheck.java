package com.markone.app;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Debug;
import java.io.BufferedReader;
import java.io.File;
import java.io.InputStreamReader;
import java.lang.reflect.Method;

public final class RootCheck {
    private static final boolean NATIVE_LOADED;
    private static final Throwable NATIVE_LOAD_ERROR;

    static {
        boolean loaded = false;
        Throwable error = null;
        try {
            System.loadLibrary("rootcheck");
            loaded = true;
        } catch (Throwable t) {
            error = t;
        }
        NATIVE_LOADED = loaded;
        NATIVE_LOAD_ERROR = error;
    }

    private static final String[] SU_PATHS = {
        "/system/bin/su",
        "/system/xbin/su",
        "/sbin/su",
        "/vendor/bin/su",
        "/su/bin/su",
        "/system/sd/xbin/su",
        "/system/bin/failsafe/su",
        "/data/local/xbin/su",
        "/data/local/bin/su",
        "/data/local/su",
        "/system/app/Superuser.apk",
        "/system/priv-app/Superuser.apk",
        "/data/adb/magisk",
        "/data/adb/ksu",
        "/data/adb/ap",
        "/sbin/.magisk"
    };

    private static final String[] ROOT_PACKAGES = {
        "com.topjohnwu.magisk",
        "eu.chainfire.supersu",
        "com.koushikdutta.superuser",
        "com.noshufou.android.su",
        "com.thirdparty.superuser",
        "com.yellowes.su",
        "me.weishu.kernelsu",
        "me.bmax.apatch",
        "com.saurik.substrate",
        "de.robv.android.xposed.installer",
        "org.lsposed.manager"
    };

    private RootCheck() {}

    private static native boolean isNativeRooted();
    private static native boolean isNativeTampered(boolean checkDebugger);

    public static boolean isNativeIntegrityCompromised() {
        if (!NATIVE_LOADED) {
            return true;
        }
        return isNativeRooted() || isNativeTampered(true);
    }

    public static boolean isDeviceRooted(Context context) {
        if (context == null) {
            throw new IllegalStateException("Application context is unavailable for root check.");
        }
        if (!NATIVE_LOADED) {
            throw new IllegalStateException("Native root check library failed to load.", NATIVE_LOAD_ERROR);
        }

        boolean isRelease = (context.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) == 0;
        if (isNativeRooted()) {
            return true;
        }
        if (isNativeTampered(isRelease)) {
            return true;
        }
        if (isRelease && (Debug.isDebuggerConnected() || Debug.waitingForDebugger())) {
            return true;
        }
        if (hasRootFiles()) {
            return true;
        }
        if (hasRootPackages(context)) {
            return true;
        }
        if (hasDangerousBuildProps()) {
            return true;
        }
        if (canExecuteSu()) {
            return true;
        }
        return false;
    }

    private static boolean hasRootFiles() {
        for (String path : SU_PATHS) {
            if (new File(path).exists()) {
                return true;
            }
        }
        String envPath = System.getenv("PATH");
        if (envPath != null && !envPath.isEmpty()) {
            for (String dir : envPath.split(":")) {
                if (!dir.isEmpty() && new File(dir, "su").exists()) {
                    return true;
                }
            }
        }
        return false;
    }

    private static boolean hasRootPackages(Context context) {
        PackageManager pm = context.getPackageManager();
        if (pm == null) {
            return false;
        }
        for (String pkg : ROOT_PACKAGES) {
            try {
                pm.getPackageInfo(pkg, 0);
                return true;
            } catch (PackageManager.NameNotFoundException ignored) {
                // Package not installed
            }
        }
        return false;
    }

    private static boolean hasDangerousBuildProps() {
        String buildTags = Build.TAGS;
        if (buildTags != null && buildTags.contains("test-keys")) {
            return true;
        }
        String roDebuggable = getSystemProperty("ro.debuggable");
        if ("1".equals(roDebuggable)) {
            return true;
        }
        String roSecure = getSystemProperty("ro.secure");
        if ("0".equals(roSecure)) {
            return true;
        }
        return false;
    }

    private static String getSystemProperty(String key) {
        try {
            Class<?> systemProperties = Class.forName("android.os.SystemProperties");
            Method get = systemProperties.getMethod("get", String.class, String.class);
            Object value = get.invoke(null, key, "");
            return value != null ? value.toString().trim() : "";
        } catch (Throwable ignored) {
            return "";
        }
    }

    private static boolean canExecuteSu() {
        Process process = null;
        try {
            process = Runtime.getRuntime().exec(new String[]{"which", "su"});
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
                String line = reader.readLine();
                return line != null && !line.trim().isEmpty();
            }
        } catch (Throwable ignored) {
            return false;
        } finally {
            if (process != null) {
                process.destroy();
            }
        }
    }
}
