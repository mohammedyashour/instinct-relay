// Minimal llama.cpp bridge for the Instinct Relay app: load a GGUF model, run one chat turn (template applied by llama.cpp), return UTF-8 bytes.
#include <jni.h>
#include <android/log.h>
#include <string>
#include <cstring>
#include <vector>
#include <atomic>
#include "llama.h"

struct Llm { llama_model *model; llama_context *ctx; const llama_vocab *vocab; };
static std::atomic<bool> g_cancel(false);
static bool g_init = false;

extern "C" {

JNIEXPORT jlong JNICALL Java_com_instinct_relay_Native_llmLoad(JNIEnv *env, jclass, jstring jpath, jint nctx, jint threads) {
    if (!g_init) { llama_backend_init(); g_init = true; }
    const char *p = env->GetStringUTFChars(jpath, nullptr);
    llama_model_params mp = llama_model_default_params();
    mp.use_mmap = true;
    llama_model *m = llama_model_load_from_file(p, mp);
    env->ReleaseStringUTFChars(jpath, p);
    if (!m) return 0;
    llama_context_params cp = llama_context_default_params();
    cp.n_ctx = nctx; cp.n_batch = 512; cp.n_threads = threads; cp.n_threads_batch = threads;
    llama_context *c = llama_init_from_model(m, cp);
    if (!c) { llama_model_free(m); return 0; }
    Llm *l = new Llm{m, c, llama_model_get_vocab(m)};
    return (jlong) l;
}

JNIEXPORT void JNICALL Java_com_instinct_relay_Native_llmCancel(JNIEnv *, jclass) { g_cancel = true; }

JNIEXPORT void JNICALL Java_com_instinct_relay_Native_llmFree(JNIEnv *, jclass, jlong h) {
    Llm *l = (Llm *) h; if (!l) return;
    llama_free(l->ctx); llama_model_free(l->model); delete l;
}

// returns the answer as UTF-8 bytes, or null on failure
static jbyteArray chatImpl(JNIEnv *env, jlong h, jobjectArray roles, jobjectArray contents, jint maxTokens, jfloat temp, jobject cb) {
    Llm *l = (Llm *) h; if (!l) return nullptr;
    g_cancel = false;
    int n = env->GetArrayLength(roles);
    std::vector<std::string> rs(n), cs(n);
    std::vector<llama_chat_message> msgs(n);
    for (int i = 0; i < n; i++) {
        jstring a = (jstring) env->GetObjectArrayElement(roles, i); jstring b = (jstring) env->GetObjectArrayElement(contents, i);
        const char *x = env->GetStringUTFChars(a, nullptr); rs[i] = x; env->ReleaseStringUTFChars(a, x);
        const char *y = env->GetStringUTFChars(b, nullptr); cs[i] = y; env->ReleaseStringUTFChars(b, y);
        msgs[i] = {rs[i].c_str(), cs[i].c_str()};
    }
    const char *tmpl = llama_model_chat_template(l->model, nullptr);
    if (!tmpl) tmpl = "chatml";
    std::string prompt;
    if (strstr(tmpl, "<|turn>") != nullptr) {
        // Gemma 4 uses <|turn>role ... <turn|> markers that the legacy llama_chat_apply_template does not know.
        // Same layout as Google's canonical template with thinking off (BOS is added by the tokenizer below).
        size_t i0 = 0;
        if (n > 0 && (rs[0] == "system" || rs[0] == "developer")) {
            prompt += "<|turn>system\n" + cs[0] + "<turn|>\n";
            i0 = 1;
        }
        for (size_t i = i0; i < (size_t) n; i++) {
            const std::string role = rs[i] == "assistant" ? "model" : rs[i];
            prompt += "<|turn>" + role + "\n" + cs[i] + "<turn|>\n";
        }
        prompt += "<|turn>model\n";
    } else {
        size_t total = 0; for (auto &c : cs) total += c.size() + 32;
        std::vector<char> buf(total * 2 + 1024);
        int len = llama_chat_apply_template(tmpl, msgs.data(), n, true, buf.data(), (int) buf.size());
        if (len > (int) buf.size()) { buf.resize(len + 16); len = llama_chat_apply_template(tmpl, msgs.data(), n, true, buf.data(), (int) buf.size()); }
        if (len < 0) return nullptr;
        prompt.assign(buf.data(), len);
    }
    int nctx = (int) llama_n_ctx(l->ctx);
    std::vector<llama_token> toks(prompt.size() + 16);
    int nt = llama_tokenize(l->vocab, prompt.c_str(), (int) prompt.size(), toks.data(), (int) toks.size(), true, true);
    if (nt < 0) return nullptr;
    toks.resize(nt);
    int room = nctx - maxTokens - 8;
    if (room < 64) return nullptr;
    if ((int) toks.size() > room) toks.erase(toks.begin(), toks.begin() + (toks.size() - room)); // keep the newest part of a very long prompt
    llama_memory_clear(llama_get_memory(l->ctx), true);
    int nb = (int) llama_n_batch(l->ctx);
    for (int i = 0; i < (int) toks.size(); i += nb) {
        int c = std::min(nb, (int) toks.size() - i);
        llama_batch b = llama_batch_get_one(toks.data() + i, c);
        if (llama_decode(l->ctx, b) != 0) return nullptr;
        if (g_cancel) return nullptr;
    }
    llama_sampler *s = llama_sampler_chain_init(llama_sampler_chain_default_params());
    llama_sampler_chain_add(s, llama_sampler_init_penalties(64, 1.1f, 0.0f, 0.0f));
    llama_sampler_chain_add(s, llama_sampler_init_top_k(40));
    llama_sampler_chain_add(s, llama_sampler_init_top_p(0.9f, 1));
    llama_sampler_chain_add(s, llama_sampler_init_temp(temp));
    llama_sampler_chain_add(s, llama_sampler_init_dist(1234));
    std::string out, pend;
    for (int i = 0; i < maxTokens && !g_cancel; i++) {
        llama_token t = llama_sampler_sample(s, l->ctx, -1);
        if (llama_vocab_is_eog(l->vocab, t)) break;
        char piece[256];
        int pl = llama_token_to_piece(l->vocab, t, piece, sizeof(piece), 0, false);
        if (pl > 0) {
            out.append(piece, pl);
            if (cb) {
                pend.append(piece, pl);
                size_t n = pend.size(), cut = n;
                for (size_t k = 1; k <= 3 && k <= n; k++) {
                    unsigned char b = (unsigned char) pend[n - k];
                    if ((b & 0xC0) == 0x80) continue;
                    size_t need = b >= 0xF0 ? 4 : b >= 0xE0 ? 3 : b >= 0xC0 ? 2 : 1;
                    if (k < need) cut = n - k;
                    break;
                }
                if (cut > 0) {
                    jbyteArray pa = env->NewByteArray((jsize) cut);
                    env->SetByteArrayRegion(pa, 0, (jsize) cut, (const jbyte *) pend.data());
                    jclass cc = env->GetObjectClass(cb);
                    jmethodID mid = env->GetMethodID(cc, "piece", "([B)V");
                    env->CallVoidMethod(cb, mid, pa);
                    env->DeleteLocalRef(pa); env->DeleteLocalRef(cc);
                    pend.erase(0, cut);
                }
            }
        }
        llama_batch b = llama_batch_get_one(&t, 1);
        if (llama_decode(l->ctx, b) != 0) break;
    }
    llama_sampler_free(s);
    jbyteArray r = env->NewByteArray((jsize) out.size());
    env->SetByteArrayRegion(r, 0, (jsize) out.size(), (const jbyte *) out.data());
    return r;
}

JNIEXPORT jbyteArray JNICALL Java_com_instinct_relay_Native_llmChat(JNIEnv *env, jclass, jlong h, jobjectArray roles, jobjectArray contents, jint maxTokens, jfloat temp) {
    return chatImpl(env, h, roles, contents, maxTokens, temp, nullptr);
}
JNIEXPORT jbyteArray JNICALL Java_com_instinct_relay_Native_llmChatStream(JNIEnv *env, jclass, jlong h, jobjectArray roles, jobjectArray contents, jint maxTokens, jfloat temp, jobject cb) {
    return chatImpl(env, h, roles, contents, maxTokens, temp, cb);
}

}
