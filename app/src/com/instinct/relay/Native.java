package com.instinct.relay;

// JNI bridges to the two small native libraries built from /native (llama.cpp chat and sherpa-onnx 2.0.3 speech recognition).
public class Native {
    static native long llmLoad(String path, int nctx, int threads);
    static native void llmCancel();
    static native void llmFree(long h);
    static native byte[] llmChat(long h, String[] roles, String[] contents, int maxTokens, float temp);
    static native long asrCreate(String encoder, String decoder, String tokens, int threads);
    static native byte[] asrDecode(long h, float[] pcm, int sampleRate);
    static native void asrFree(long h);
}
