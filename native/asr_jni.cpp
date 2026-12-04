// Minimal bridge to the sherpa-onnx C API (2.0.3) for offline Moonshine v2 speech recognition.
#include <jni.h>
#include <string.h>
#include <string>
#include "c-api.h"

extern "C" {

JNIEXPORT jlong JNICALL Java_com_instinct_relay_Native_asrCreate(JNIEnv *env, jclass, jstring jenc, jstring jdec, jstring jtok, jint threads) {
    const char *enc = env->GetStringUTFChars(jenc, nullptr);
    const char *dec = env->GetStringUTFChars(jdec, nullptr);
    const char *tok = env->GetStringUTFChars(jtok, nullptr);
    SherpaOnnxOfflineRecognizerConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.feat_config.sample_rate = 16000;
    cfg.feat_config.feature_dim = 80;
    cfg.model_config.moonshine.encoder = enc;
    cfg.model_config.moonshine.merged_decoder = dec;
    cfg.model_config.tokens = tok;
    cfg.model_config.num_threads = threads;
    cfg.model_config.provider = "cpu";
    cfg.decoding_method = "greedy_search";
    const SherpaOnnxOfflineRecognizer *r = SherpaOnnxCreateOfflineRecognizer(&cfg);
    env->ReleaseStringUTFChars(jenc, enc); env->ReleaseStringUTFChars(jdec, dec); env->ReleaseStringUTFChars(jtok, tok);
    return (jlong) r;
}

JNIEXPORT jbyteArray JNICALL Java_com_instinct_relay_Native_asrDecode(JNIEnv *env, jclass, jlong h, jfloatArray jpcm, jint sr) {
    const SherpaOnnxOfflineRecognizer *r = (const SherpaOnnxOfflineRecognizer *) h; if (!r) return nullptr;
    jsize n = env->GetArrayLength(jpcm);
    jfloat *pcm = env->GetFloatArrayElements(jpcm, nullptr);
    const SherpaOnnxOfflineStream *s = SherpaOnnxCreateOfflineStream(r);
    SherpaOnnxAcceptWaveformOffline(s, sr, pcm, n);
    SherpaOnnxDecodeOfflineStream(r, s);
    const SherpaOnnxOfflineRecognizerResult *res = SherpaOnnxGetOfflineStreamResult(s);
    std::string text = res && res->text ? res->text : "";
    if (res) SherpaOnnxDestroyOfflineRecognizerResult(res);
    SherpaOnnxDestroyOfflineStream(s);
    env->ReleaseFloatArrayElements(jpcm, pcm, JNI_ABORT);
    jbyteArray out = env->NewByteArray((jsize) text.size());
    env->SetByteArrayRegion(out, 0, (jsize) text.size(), (const jbyte *) text.data());
    return out;
}

JNIEXPORT void JNICALL Java_com_instinct_relay_Native_asrFree(JNIEnv *, jclass, jlong h) {
    if (h) SherpaOnnxDestroyOfflineRecognizer((const SherpaOnnxOfflineRecognizer *) h);
}

}
