#include <jni.h>
#include <ctype.h>
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {

bool pathExists(const char* path) {
    if (access(path, F_OK) == 0) {
        return true;
    }
    struct stat st;
    return stat(path, &st) == 0;
}

bool containsIgnoreCase(const char* haystack, const char* needle) {
    if (!haystack || !needle || !*needle) {
        return false;
    }
    size_t needleLen = strlen(needle);
    for (const char* p = haystack; *p; ++p) {
        size_t i = 0;
        while (i < needleLen && p[i] &&
               tolower(static_cast<unsigned char>(p[i])) ==
                   tolower(static_cast<unsigned char>(needle[i]))) {
            ++i;
        }
        if (i == needleLen) {
            return true;
        }
    }
    return false;
}

bool hasSuspiciousProcMaps() {
    FILE* fp = fopen("/proc/self/maps", "r");
    if (!fp) {
        return false;
    }
    char line[1024];
    bool detected = false;
    const char* markers[] = {
        "frida",
        "gum-js-loop",
        "xposed",
        "lsposed",
        "substrate",
        "magisk"
    };
    const size_t markerCount = sizeof(markers) / sizeof(markers[0]);
    while (fgets(line, sizeof(line), fp) != nullptr) {
        for (size_t i = 0; i < markerCount; ++i) {
            if (containsIgnoreCase(line, markers[i])) {
                detected = true;
                break;
            }
        }
        if (detected) {
            break;
        }
    }
    fclose(fp);
    return detected;
}

bool hasFridaThreads() {
    DIR* dir = opendir("/proc/self/task");
    if (!dir) {
        return false;
    }
    struct dirent* entry;
    bool detected = false;
    while ((entry = readdir(dir)) != nullptr) {
        if (entry->d_name[0] == '.') {
            continue;
        }
        char commPath[256];
        snprintf(commPath, sizeof(commPath), "/proc/self/task/%s/comm", entry->d_name);
        FILE* fp = fopen(commPath, "r");
        if (!fp) {
            continue;
        }
        char comm[128];
        if (fgets(comm, sizeof(comm), fp) != nullptr) {
            if (containsIgnoreCase(comm, "gum-js-loop") ||
                containsIgnoreCase(comm, "pool-frida") ||
                containsIgnoreCase(comm, "frida")) {
                detected = true;
            }
        }
        fclose(fp);
        if (detected) {
            break;
        }
    }
    closedir(dir);
    return detected;
}

bool hasFridaListeningPort() {
    const char* tcpFiles[] = {"/proc/net/tcp", "/proc/net/tcp6"};
    for (size_t i = 0; i < 2; ++i) {
        FILE* fp = fopen(tcpFiles[i], "r");
        if (!fp) {
            continue;
        }
        char line[512];
        bool detected = false;
        while (fgets(line, sizeof(line), fp) != nullptr) {
            // 0x69A2 == 27042 (default frida-server port), state 0A == TCP_LISTEN
            if (containsIgnoreCase(line, ":69A2 ") && containsIgnoreCase(line, " 0A ")) {
                detected = true;
                break;
            }
        }
        fclose(fp);
        if (detected) {
            return true;
        }
    }
    return false;
}

bool isTracerAttached() {
    FILE* fp = fopen("/proc/self/status", "r");
    if (!fp) {
        return false;
    }
    char line[256];
    bool traced = false;
    while (fgets(line, sizeof(line), fp) != nullptr) {
        if (strncmp(line, "TracerPid:", 10) == 0) {
            int pid = atoi(line + 10);
            if (pid > 0) {
                traced = true;
            }
            break;
        }
    }
    fclose(fp);
    return traced;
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

extern "C" JNIEXPORT jboolean JNICALL
Java_com_markone_app_RootCheck_isNativeTampered(
    JNIEnv* /* env */,
    jclass /* clazz */,
    jboolean checkDebugger
) {
    if (hasSuspiciousProcMaps() || hasFridaThreads() || hasFridaListeningPort()) {
        return JNI_TRUE;
    }
    if (checkDebugger == JNI_TRUE && isTracerAttached()) {
        return JNI_TRUE;
    }
    return JNI_FALSE;
}
