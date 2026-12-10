#include <jni.h>
#include <unistd.h>
#include <sys/stat.h>

namespace {

bool pathExists(const char* path) {
    if (access(path, F_OK) == 0) {
        return true;
    }
    struct stat st;
    return stat(path, &st) == 0;
}

} // namespace

extern "C" JNIEXPORT jboolean JNICALL
Java_com_markone_app_RootCheck_isNativeRooted(JNIEnv* /* env */, jclass /* clazz */) {
    const char* paths[] = {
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
        "/sbin/.magisk",
        "/cache/magisk.log"
    };

    const size_t count = sizeof(paths) / sizeof(paths[0]);
    for (size_t i = 0; i < count; ++i) {
        if (pathExists(paths[i])) {
            return JNI_TRUE;
        }
    }

    return JNI_FALSE;
}
