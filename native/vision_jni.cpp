// Offline image understanding for the Instinct Relay app: a llama.cpp vision model (GGUF) plus its mmproj file, driven through llama.cpp's mtmd library.
// Everything runs on the phone. No network code here.
#include <jni.h>
#include <android/log.h>
#include <string>
#include <vector>
#include <atomic>
#include <algorithm>
#include "llama.h"
#include "mtmd.h"
#include "mtmd-helper.h"

struct Vis { llama_model *model; llama_context *ctx; const llama_vocab *vocab; mtmd_context *mtmd; };
static std::atomic<bool> g_vcancel(false);
static bool g_vinit = false;

extern "C" {

JNIEXPORT jlong JNICALL Java_com_instinct_relay_Native_visionLoad(JNIEnv *env, jclass, jstring jmodel, jstring jproj, jint nctx, jint threads) {
    if (!g_vinit) { llama_backend_init(); g_vinit = true; }
    const char *mp = env->GetStringUTFChars(jmodel, nullptr);
    const char *pp = env->GetStringUTFChars(jproj, nullptr);
    llama_model_params p = llama_model_default_params();
    p.use_mmap = true;
    llama_model *m = llama_model_load_from_file(mp, p);
    mtmd_context *mt = nullptr;
    llama_context *c = nullptr;
    if (m) {
        llama_context_params cp = llama_context_default_params();
        cp.n_ctx = nctx; cp.n_batch = 512; cp.n_threads = threads; cp.n_threads_batch = threads;
        c = llama_init_from_model(m, cp);
        if (c) {
            mtmd_context_params xp = mtmd_context_params_default();
            xp.use_gpu = false; xp.n_threads = threads; xp.print_timings = false;
            mt = mtmd_init_from_file(pp, m, xp);
        }
    }
    env->ReleaseStringUTFChars(jmodel, mp);
    env->ReleaseStringUTFChars(jproj, pp);
    if (!m || !c || !mt) {
        if (mt) mtmd_free(mt);
        if (c) llama_free(c);
        if (m) llama_model_free(m);
        return 0;
    }
    if (!mtmd_support_vision(mt)) { mtmd_free(mt); llama_free(c); llama_model_free(m); return 0; }
    return (jlong) new Vis{m, c, llama_model_get_vocab(m), mt};
}

JNIEXPORT void JNICALL Java_com_instinct_relay_Native_visionCancel(JNIEnv *, jclass) { g_vcancel = true; }

JNIEXPORT void JNICALL Java_com_instinct_relay_Native_visionFree(JNIEnv *, jclass, jlong h) {
    Vis *v = (Vis *) h; if (!v) return;
    mtmd_free(v->mtmd); llama_free(v->ctx); llama_model_free(v->model); delete v;
}

// image: encoded JPEG/PNG bytes. Returns the answer as UTF-8 bytes, or null on failure.
JNIEXPORT jbyteArray JNICALL Java_com_instinct_relay_Native_visionDescribe(JNIEnv *env, jclass, jlong h, jbyteArray jimg, jstring jprompt, jint maxTokens, jfloat temp) {
    Vis *v = (Vis *) h; if (!v) return nullptr;
    g_vcancel = false;
    jsize il = env->GetArrayLength(jimg);
    std::vector<unsigned char> img(il);
    env->GetByteArrayRegion(jimg, 0, il, (jbyte *) img.data());
    const char *pc = env->GetStringUTFChars(jprompt, nullptr);
    std::string user = std::string(mtmd_default_marker()) + "\n" + pc;
    env->ReleaseStringUTFChars(jprompt, pc);

    mtmd_bitmap *bmp = mtmd_helper_bitmap_init_from_buf(v->mtmd, img.data(), img.size());
    if (!bmp) return nullptr;

    llama_chat_message msg = {"user", user.c_str()};
    const char *tmpl = llama_model_chat_template(v->model, nullptr);
    if (!tmpl) tmpl = "chatml";
    std::vector<char> buf(user.size() * 2 + 2048);
    int len = llama_chat_apply_template(tmpl, &msg, 1, true, buf.data(), (int) buf.size());
    if (len > (int) buf.size()) { buf.resize(len + 16); len = llama_chat_apply_template(tmpl, &msg, 1, true, buf.data(), (int) buf.size()); }
    if (len < 0) { mtmd_bitmap_free(bmp); return nullptr; }
    std::string prompt(buf.data(), len);

    mtmd_input_text it; it.text = prompt.c_str(); it.add_special = true; it.parse_special = true;
    mtmd_input_chunks *chunks = mtmd_input_chunks_init();
    const mtmd_bitmap *bs[1] = {bmp};
    int32_t tr = mtmd_tokenize(v->mtmd, chunks, &it, bs, 1);
    mtmd_bitmap_free(bmp);
    if (tr != 0) { mtmd_input_chunks_free(chunks); return nullptr; }

    llama_memory_clear(llama_get_memory(v->ctx), true);
    llama_pos n_past = 0;
    int32_t er = mtmd_helper_eval_chunks(v->mtmd, v->ctx, chunks, 0, 0, (int32_t) llama_n_batch(v->ctx), true, &n_past);
    mtmd_input_chunks_free(chunks);
    if (er != 0) return nullptr;

    llama_sampler *s = llama_sampler_chain_init(llama_sampler_chain_default_params());
    llama_sampler_chain_add(s, llama_sampler_init_top_k(40));
    llama_sampler_chain_add(s, llama_sampler_init_top_p(0.9f, 1));
    llama_sampler_chain_add(s, llama_sampler_init_temp(temp));
    llama_sampler_chain_add(s, llama_sampler_init_dist(1234));
    std::string out;
    int nctx = (int) llama_n_ctx(v->ctx);
    for (int i = 0; i < maxTokens && !g_vcancel && n_past < nctx - 1; i++) {
        llama_token t = llama_sampler_sample(s, v->ctx, -1);
        if (llama_vocab_is_eog(v->vocab, t)) break;
        char piece[256];
        int pl = llama_token_to_piece(v->vocab, t, piece, sizeof(piece), 0, false);
        if (pl > 0) out.append(piece, pl);
        llama_batch b = llama_batch_get_one(&t, 1);
        if (llama_decode(v->ctx, b) != 0) break;
        n_past++;
    }
    llama_sampler_free(s);
    jbyteArray r = env->NewByteArray((jsize) out.size());
    env->SetByteArrayRegion(r, 0, (jsize) out.size(), (const jbyte *) out.data());
    return r;
}

}
