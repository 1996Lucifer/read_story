// JNI bridge between TinyAsr.kt and the TinyASR library (Apache-2.0). Build: tools/build_native.sh
#define _GNU_SOURCE
#include <jni.h>
#include <sched.h>
#include <stdio.h>
#include <time.h>
#include "tinyasr.h"

#define FN(name) JNIEXPORT JNICALL Java_codewebers_read_1story_TinyAsr_##name

static double now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec * 1e-9;
}

static void throw_state(JNIEnv *env, const char *message) {
    (*env)->ThrowNew(env, (*env)->FindClass(env, "java/lang/IllegalStateException"), message);
}

// The library returns standard UTF-8, NewStringUTF expects Java's own variant: hand over bytes instead.
static jbyteArray bytes(JNIEnv *env, const char *s) {
    jsize n = 0;
    if (s == NULL) return NULL;
    while (s[n]) n++;
    jbyteArray a = (*env)->NewByteArray(env, n);
    if (a != NULL) (*env)->SetByteArrayRegion(env, a, 0, n, (const jbyte *)s);
    return a;
}

jlong FN(nativeLoad)(JNIEnv *env, jclass c, jstring model, jstring vad) {
    char err[512] = "";
    const char *m = (*env)->GetStringUTFChars(env, model, NULL), *v = (*env)->GetStringUTFChars(env, vad, NULL);
    tinyasr_models *h = tinyasr_load_file(m, v, err, sizeof err);
    (*env)->ReleaseStringUTFChars(env, model, m);
    (*env)->ReleaseStringUTFChars(env, vad, v);
    if (h == NULL) throw_state(env, err);
    return (jlong)(intptr_t)h;
}

// Keeps the calling thread on the phone's fastest cores and lets the library use them. Call before the first session.
jint FN(nativeUseBigCores)(JNIEnv *env, jclass c, jlong h) {
    int cap[CPU_SETSIZE], n = 0, max = 0, big = 0;
    for (; n < CPU_SETSIZE; n++) {
        char path[64];
        snprintf(path, sizeof path, "/sys/devices/system/cpu/cpu%d/cpu_capacity", n);
        FILE *f = fopen(path, "r");
        if (f == NULL) break;
        if (fscanf(f, "%d", &cap[n]) != 1) cap[n] = 0;
        fclose(f);
        if (cap[n] > max) max = cap[n];
    }
    cpu_set_t set;
    CPU_ZERO(&set);
    for (int i = 0; i < n; i++)
        if (max > 0 && cap[i] * 10 >= max * 9) { CPU_SET(i, &set); big++; }
    if (big > 0) sched_setaffinity(0, sizeof set, &set);
    tinyasr_set_threads((tinyasr_models *)(intptr_t)h, big > 4 ? 4 : big > 0 ? big : 1);
    return big;
}

jlong FN(nativeNewSession)(JNIEnv *env, jclass c, jlong h, jstring lang) {
    char err[512] = "";
    const char *l = (*env)->GetStringUTFChars(env, lang, NULL);
    tinyasr_session *s = tinyasr_session_new((const tinyasr_models *)(intptr_t)h, l, now, 0, 1, err, sizeof err);
    (*env)->ReleaseStringUTFChars(env, lang, l);
    if (s == NULL) throw_state(env, err);
    return (jlong)(intptr_t)s;
}

jbyteArray FN(nativePush)(JNIEnv *env, jclass c, jlong s, jfloatArray pcm, jint n) {
    jfloat *p = (*env)->GetFloatArrayElements(env, pcm, NULL);
    if (p == NULL) return NULL;
    if (n > (*env)->GetArrayLength(env, pcm)) n = (*env)->GetArrayLength(env, pcm);
    const char *json = tinyasr_session_push((tinyasr_session *)(intptr_t)s, p, n < 0 ? 0 : (size_t)n);
    (*env)->ReleaseFloatArrayElements(env, pcm, p, JNI_ABORT);
    return bytes(env, json);
}

jbyteArray FN(nativeFinish)(JNIEnv *env, jclass c, jlong s) {
    return bytes(env, tinyasr_session_finish((tinyasr_session *)(intptr_t)s));
}

void FN(nativeFreeSession)(JNIEnv *env, jclass c, jlong s) { tinyasr_session_free((tinyasr_session *)(intptr_t)s); }

void FN(nativeFree)(JNIEnv *env, jclass c, jlong h) { tinyasr_free((tinyasr_models *)(intptr_t)h); }
