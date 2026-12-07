package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;

import org.apache.commons.compress.archivers.tar.TarArchiveEntry;
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream;
import org.apache.commons.compress.compressors.bzip2.BZip2CompressorInputStream;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.util.List;

// Offline conversation for Phoenix: speech recognition (Moonshine Arabic) and a small chat model (Qwen2.5), both on the phone.
// Models are public files downloaded once (nothing about the user is sent), checked against a pinned SHA-256, kept in private storage.
// In offline mode nothing is sent to the internet. The chat model only produces text: it can never start a call, SMS, alarm or app.
public class OfflineAi {
    static final class M {
        final String id, label, desc, url, sha, kind; final int mb;
        M(String id, String label, String desc, String url, String sha, String kind, int mb) {
            this.id = id; this.label = label; this.desc = desc; this.url = url; this.sha = sha; this.kind = kind; this.mb = mb;
        }
    }
    static final M[] MODELS = {
        new M("asr", "فهم الكلام (موونشاين عربي)", "تحويل صوتك لنص بدون إنترنت. رخصة Moonshine Community: للاستخدام غير التجاري فقط. دقته باللهجة غير مجرّبة، وبيعطي تشكيل بنشيله.",
            "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-moonshine-base-ar-quantized-2026-02-27.tar.bz2",
            "4d3f16fe354d8536d3323d3eaf4c12fafb1976b5dc0a12862ab25934da94285b", "tar", 119),
        new M("llm05", "نموذج المحادثة الصغير (Qwen2.5 0.5B)", "رخصة Apache-2.0. صغير وسريع، لكن عربيته ضعيفة وبيغلط كثير. للأسئلة البسيطة.",
            "https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_0.gguf",
            "7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed", "gguf", 429),
        new M("llm15", "نموذج المحادثة الأقوى (Qwen2.5 1.5B)", "اختياري. أفضل بالعربية لكن أبطأ وبياخذ ذاكرة أكثر. بيحتاج جهاز قوي.",
            "https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_0.gguf",
            "dcd819ff094852c38faba6873d8ff0c9d51eadb2844539e52042ae5d647bbfdb", "gguf", 1066),
        new M("gemma270", "Gemma 3 270M", "رخصة Gemma (شروط جوجل للاستخدام). صغير جداً، عربيته ضعيفة.",
            "https://huggingface.co/unsloth/gemma-3-270m-it-GGUF/resolve/main/gemma-3-270m-it-Q4_0.gguf",
            "e479ea2962bdcdc7e6321b91148b9ac2f516f649e0921412561d4936aadef158", "gguf", 242),
        new M("smol360", "SmolLM2 360M", "رخصة Apache-2.0. إنجليزي أساساً، عربيته ضعيفة جداً. سريع.",
            "https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_0.gguf",
            "c3608933eb6e5763b87f769bda40c204dc158333668c7af214644fe39da58627", "gguf", 230),
        new M("gemma1b", "Gemma 3 1B", "رخصة Gemma (شروط جوجل للاستخدام). أفضل من 270M بالعربية، بياخذ ذاكرة أكثر.",
            "https://huggingface.co/ggml-org/gemma-3-1b-it-GGUF/resolve/main/gemma-3-1b-it-Q4_K_M.gguf",
            "8ccc5cd1f1b3602548715ae25a66ed73fd5dc68a210412eea643eb20eb75a135", "gguf", 806),
        new M("qwen3_4b", "Qwen3 4B (متوسط)", "نموذج متوسط من علي بابا. أفضل بكثير من النماذج الصغيرة وعربيته مقبولة. بياخذ حوالي 4 جيجا رام. يشتغل على جوالات 8 جيجا.",
            "https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/bc640142c66e1fdd12af0bd68f40445458f3869b/Qwen3-4B-Q4_K_M.gguf",
            "7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5", "gguf", 2497),
        new M("qwen3_8b", "Qwen3 8B (قوي)", "نموذج قوي. بياخذ حوالي 7 جيجا رام وبطيء (تقديراً 4 إلى 8 كلمات بالثانية، ما انقاس). مناسب لجوال 12 جيجا فقط.",
            "https://huggingface.co/Qwen/Qwen3-8B-GGUF/resolve/7c41481f57cb95916b40956ab2f0b139b296d974/Qwen3-8B-Q4_K_M.gguf",
            "d98cdcbd03e17ce47681435b5150e34c1417f50b5c0019dd560e4882c5745785", "gguf", 5028),
        new M("qwen3_14b", "Qwen3 14B (الأقوى، ثقيل جداً)", "الأقوى، لكن يحتاج حوالي 11 جيجا رام. على جوال 12 جيجا ممكن يسكّر التطبيق أو يتأخر كثير. جرّبه على مسؤوليتك.",
            "https://huggingface.co/Qwen/Qwen3-14B-GGUF/resolve/530227a7d994db8eca5ab5ced2fb692b614357fd/Qwen3-14B-Q4_K_M.gguf",
            "500a8806e85ee9c83f3ae08420295592451379b4f8cf2d0f41c15dffeb6b81f0", "gguf", 9002),
        new M("hermes3_3b", "Nous Hermes 3 (3B، متوسط)", "نموذج هيرميس من Nous Research على Llama 3.2. متوسط الحجم وسريع. عربيته محدودة. بياخذ حوالي 3.5 جيجا رام.",
            "https://huggingface.co/NousResearch/Hermes-3-Llama-3.2-3B-GGUF/resolve/3cd927095d8cbab12c743f932aa63b6f7bbfa141/Hermes-3-Llama-3.2-3B.Q4_K_M.gguf",
            "91776fe0f6cd7483d9d5e06162fdd1f8f0262c15ced269791b4d96a655e8a5a2", "gguf", 2019),
        new M("hermes3_8b", "Nous Hermes 3 (8B، قوي)", "هيرميس 3 القوي على Llama 3.1. بياخذ حوالي 7 جيجا رام. مناسب لجوال 12 جيجا فقط.",
            "https://huggingface.co/NousResearch/Hermes-3-Llama-3.1-8B-GGUF/resolve/307a5dfb59aa38d88b6cfd32f44b8ad7c1da9fb8/Hermes-3-Llama-3.1-8B.Q4_K_M.gguf",
            "d4403ce5a6e930f4c2509456388c20d633a15ff08dd52ef3b142ff1810ec3553", "gguf", 4921),
        new M("coder15", "Qwen2.5-Coder 1.5B (برمجة، صغير)", "مختص بالبرمجة من علي بابا. رخصة Apache-2.0. صغير وسريع، يفيد في المقاطع القصيرة، لكنه ضعيف في المشاريع الكاملة.",
            "https://huggingface.co/Qwen/Qwen2.5-Coder-1.5B-Instruct-GGUF/resolve/f86cb2c1fa58255f8052cc32aeede1b7482d4361/qwen2.5-coder-1.5b-instruct-q4_0.gguf",
            "aa8353e0d0fca3a0041828701e90db7635197400f040676d11d7798665fa316e", "gguf", 1066),
        new M("coder3", "Qwen2.5-Coder 3B (برمجة، متوسط)", "مختص بالبرمجة من علي بابا. رخصة Qwen Research (Qwen2.5-Coder 3B ليس Apache، راجع صفحة الرخصة). متوسط الحجم، أحسن من 1.5B وأخف من 7B. بياخذ حوالي 3 جيجا رام.",
            "https://huggingface.co/Qwen/Qwen2.5-Coder-3B-Instruct-GGUF/resolve/f74adce6aa16316c625447af059dbebe4983757c/qwen2.5-coder-3b-instruct-q4_0.gguf",
            "282085f05511706c7b59b32ccabfc452f214771076298c29183e595c576417e0", "gguf", 1998),
        new M("coder7", "Qwen2.5-Coder 7B (برمجة، قوي)", "أقوى نموذج برمجة يشتغل هنا. رخصة Apache-2.0. بياخذ حوالي 6 جيجا رام وبطيء. مناسب لجوال 12 جيجا.",
            "https://huggingface.co/Qwen/Qwen2.5-Coder-7B-Instruct-GGUF/resolve/13fb94bfda8c8cf22497dc57b78f391a9acb426a/qwen2.5-coder-7b-instruct-q4_0.gguf",
            "8561411b4705cbf2d105cf8e2084c6d6f1bcaba415249ce65fc5f21230d4961b", "gguf", 4431),
        new M("r1qwen7", "DeepSeek-R1 المقطّر 7B (تفكير)", "ديب سيك R1 مقطّر على Qwen 7B. رخصة MIT. بيفكر قبل ما يجاوب، فأبطأ، وبيحتاج حوالي 6 جيجا رام. قوي بالمنطق والحساب وأقل بالتنسيق.",
            "https://huggingface.co/unsloth/DeepSeek-R1-Distill-Qwen-7B-GGUF/resolve/097680e4eed7a83b3df6b0bb5e5134099cadf1b0/DeepSeek-R1-Distill-Qwen-7B-Q4_K_M.gguf",
            "78272d8d32084548bd450394a560eb2d70de8232ab96a725769b1f9171235c1c", "gguf", 4683),
        new M("hermes4_14b", "Nous Hermes 4 (14B، ثقيل جداً)", "هيرميس 4 مبني على Qwen3 14B. يحتاج حوالي 11 جيجا رام: على جوال 12 جيجا ممكن يسكّر التطبيق. جرّبه على مسؤوليتك.",
            "https://huggingface.co/bartowski/NousResearch_Hermes-4-14B-GGUF/resolve/0693c8f45031215d6734406947e6b43d1b3ee0de/NousResearch_Hermes-4-14B-Q4_K_M.gguf",
            "7ad9be1e446e3da0c149fdf55284c90be666d3e13c6e2581587853f4f9538073", "gguf", 9002),
        new M("glm4_9b", "GLM-4 9B (قوي)", "نموذج GLM من Zhipu. بياخذ حوالي 8 جيجا رام. مناسب لجوال 12 جيجا فقط. ما انجرّب على جوال.",
            "https://huggingface.co/bartowski/THUDM_GLM-4-9B-0414-GGUF/resolve/211924cd949e153b1017ed635e5b127d0b594e6f/THUDM_GLM-4-9B-0414-Q4_K_M.gguf",
            "2b95f0b88eca423bfb874c4f8e7b9574ec76acab2befd272076e8a8dce31216a", "gguf", 6167),
        new M("glmedge_4b", "GLM-Edge 4B (متوسط)", "GLM-Edge من Zhipu. أقدم وأضعف، طول المحادثة قصير (حوالي 3 آلاف كلمة) وعربيته ضعيفة. بياخذ حوالي 4 جيجا رام.",
            "https://huggingface.co/zai-org/glm-edge-4b-chat-gguf/resolve/e168d9e95cf9af8bfbe54e04df7123516a51415d/ggml-model-Q4_K_M.gguf",
            "8868cf22ae605bb294e40bfcb8924d94368e8c9f8741c4aedf21ecece7b1bdb1", "gguf", 2627),
        new M("gemma3n_e2b", "Gemma 3n E2B (متوسط)", "نموذج Gemma 3n من جوجل، مصمم للجوالات. شغّال مثل نموذج 2 مليار. عربيته أحسن من Gemma 3 الصغير. بياخذ حوالي 4 جيجا رام. نص فقط هنا (بدون صورة وصوت). ما انجرّب على جوال.",
            "https://huggingface.co/unsloth/gemma-3n-E2B-it-GGUF/resolve/d7bd20d510eff26f3f95260c50f032fee8931a35/gemma-3n-E2B-it-Q4_K_M.gguf",
            "189d42b4303cb1078ea8d00963f437cd6d884069b7ba2ba80b38cd09585dc415", "gguf", 3027),
        new M("gemma3n_e4b", "Gemma 3n E4B (قوي)", "Gemma 3n الأكبر من جوجل. بياخذ حوالي 6 جيجا رام. مناسب لجوال 8 جيجا وأكثر. نص فقط (بدون صورة وصوت). ما انجرّب على جوال.",
            "https://huggingface.co/unsloth/gemma-3n-E4B-it-GGUF/resolve/90fa8b0e431faeae50c305828bc260d6f71720e1/gemma-3n-E4B-it-Q4_K_M.gguf",
            "43b489bb77a81bda85180e7c490d40ad7f1d5c2ce654c9b05e15e104bd3c777e", "gguf", 4539),
        new M("gemma4_e2b", "Gemma 4 E2B (جديد، متوسط)", "Gemma 4 من جوجل، الجيل الجديد. رخصة Apache-2.0. شغّال مثل نموذج 2 مليار فعّال، وعربيته أحسن من Gemma 3. بياخذ حوالي 6 جيجا رام. نص فقط هنا. ما انجرّب على جوال.",
            "https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/0314792d7f1f7e229411f620751375812bb9faf2/gemma-4-E2B-it-Q4_K_M.gguf",
            "740185b21d22ceb83a11c3aa62ad5842ef32c70f6096d756bbee85a1e4ec34b8", "gguf", 3107),
        new M("gemma4_e4b", "Gemma 4 E4B (جديد، قوي)", "Gemma 4 الأكبر من جوجل. رخصة Apache-2.0. بياخذ حوالي 8 جيجا رام. مناسب لجوال 12 جيجا. نص فقط هنا. ما انجرّب على جوال.",
            "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/bfc15c382204943c3a8fff0c750b94ae2364d7a3/gemma-4-E4B-it-Q4_K_M.gguf",
            "85a896a047553e842f25297ee5b031d64ff30147d9c4af17b1e4b394cd1fab87", "gguf", 4977),
        new M("moonlight16", "Kimi Moonlight 16B-A3B (ثقيل جداً)", "نموذج من Moonshot (شركة Kimi). هذا الأصغر المفتوح، وهو حجم 16 مليار مع 3 مليار نشطة. الملف 10.5 جيجا وكله لازم يكون بالذاكرة، فعلى جوال 12 جيجا غالباً يسكّر التطبيق. جرّبه على مسؤوليتك. نص فقط.",
            "https://huggingface.co/gabriellarson/Moonlight-16B-A3B-Instruct-GGUF/resolve/6e9f9f427482f8231466c200351d0f4d28e9f6de/Moonlight-16B-A3B-Instruct-Q4_K_M.gguf",
            "2b113655999f11730a6dc31b7ba93463e6523a323f46074b01c55d96101df360", "gguf", 10541),
        // Vision (image understanding): each model is two files, the language model and its mmproj. Apache-2.0, ggml-org.
        new M("v256", "SmolVLM 256M (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM-256M-Instruct-GGUF/resolve/main/SmolVLM-256M-Instruct-Q8_0.gguf",
            "2a31195d3769c0b0fd0a4906201666108834848db768af11de1d2cef7cd35e65", "vgguf", 176),
        new M("v256p", "SmolVLM 256M (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM-256M-Instruct-GGUF/resolve/main/mmproj-SmolVLM-256M-Instruct-Q8_0.gguf",
            "7e943f7c53f0382a6fc41b6ee0c2def63ba4fded9ab8ed039cc9e2ab905e0edd", "vgguf", 104),
        new M("v500", "SmolVLM 500M (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM-500M-Instruct-GGUF/resolve/main/SmolVLM-500M-Instruct-Q8_0.gguf",
            "9d4612de6a42214499e301494a3ecc2be0abdd9de44e663bda63f1152fad1bf4", "vgguf", 437),
        new M("v500p", "SmolVLM 500M (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM-500M-Instruct-GGUF/resolve/main/mmproj-SmolVLM-500M-Instruct-Q8_0.gguf",
            "d1eb8b6b23979205fdf63703ed10f788131a3f812c7b1f72e0119d5d81295150", "vgguf", 109),
        new M("v22", "SmolVLM2 2.2B (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF/resolve/main/SmolVLM2-2.2B-Instruct-Q4_K_M.gguf",
            "0cf76814555b8665149075b74ab6b5c1d428ea1d3d01c1918c12012e8d7c9f58", "vgguf", 1113),
        new M("v22p", "SmolVLM2 2.2B (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF/resolve/main/mmproj-SmolVLM2-2.2B-Instruct-Q8_0.gguf",
            "ae07ea1facd07dd3230c4483b63e8cda96c6944ad2481f33d531f79e892dd024", "vgguf", 593)
    };
    /** Licence text, link and RAM gate for the big chat models. A model not listed here has no special gate. minRamMb is total phone RAM; the check keeps 10% tolerance (a 12 GB phone reports about 11.2 GB). */
    static final class Info { final String license, url; final int minRamMb; Info(String l, String u, int r) { license = l; url = u; minRamMb = r; } }
    static Info info(String id) {
        switch (id) {
            case "qwen3_4b": return new Info("Apache-2.0", "https://huggingface.co/Qwen/Qwen3-4B-GGUF", 6000);
            case "qwen3_8b": return new Info("Apache-2.0", "https://huggingface.co/Qwen/Qwen3-8B-GGUF", 10000);
            case "qwen3_14b": return new Info("Apache-2.0", "https://huggingface.co/Qwen/Qwen3-14B-GGUF", 15000);
            case "hermes3_3b": return new Info("Llama 3.2 Community License", "https://www.llama.com/llama3_2/license/", 6000);
            case "hermes3_8b": return new Info("Llama 3.1 Community License", "https://www.llama.com/llama3_1/license/", 10000);
            case "hermes4_14b": return new Info("Apache-2.0", "https://huggingface.co/NousResearch/Hermes-4-14B", 15000);
            case "glm4_9b": return new Info("MIT", "https://huggingface.co/zai-org/GLM-4-9B-0414", 10000);
            case "glmedge_4b": return new Info("GLM-Edge License", "https://huggingface.co/zai-org/glm-edge-4b-chat-gguf/blob/main/LICENSE", 6000);
            case "gemma3n_e2b": return new Info("Gemma Terms of Use", "https://ai.google.dev/gemma/terms", 6000);
            case "gemma3n_e4b": return new Info("Gemma Terms of Use", "https://ai.google.dev/gemma/terms", 8000);
            case "gemma4_e2b": return new Info("Apache-2.0", "https://ai.google.dev/gemma/docs/gemma_4_license", 6000);
            case "gemma4_e4b": return new Info("Apache-2.0", "https://ai.google.dev/gemma/docs/gemma_4_license", 8000);
            case "coder15": return new Info("Apache-2.0", "https://huggingface.co/Qwen/Qwen2.5-Coder-1.5B-Instruct-GGUF", 4000);
            case "coder3": return new Info("Qwen Research License", "https://huggingface.co/Qwen/Qwen2.5-Coder-3B-Instruct-GGUF/blob/main/LICENSE", 6000);
            case "coder7": return new Info("Apache-2.0", "https://huggingface.co/Qwen/Qwen2.5-Coder-7B-Instruct-GGUF", 10000);
            case "r1qwen7": return new Info("MIT", "https://huggingface.co/deepseek-ai/DeepSeek-R1-Distill-Qwen-7B", 10000);
            case "moonlight16": return new Info("MIT", "https://huggingface.co/moonshotai/Moonlight-16B-A3B-Instruct", 15000);
            default: return null;
        }
    }

    /** Approximate parameter count in billions (total, or effective for Gemma 3n) so the UI can warn about tiny models. Unknown ids give 0. */
    static double paramsB(String id) {
        if (id == null) return 0;
        switch (id) {
            case "coder15": return 1.5; case "coder3": return 3.0; case "coder7": case "r1qwen7": return 7.0; case "gemma270": return 0.27; case "smol360": return 0.36; case "llm05": return 0.5; case "gemma1b": return 1.0; case "llm15": return 1.5;
            case "gemma3n_e2b": case "gemma4_e2b": return 2.0; case "hermes3_3b": return 3.0; case "qwen3_4b": case "glmedge_4b": case "gemma3n_e4b": case "gemma4_e4b": return 4.0;
            case "qwen3_8b": case "hermes3_8b": return 8.0; case "glm4_9b": return 9.0; case "qwen3_14b": case "hermes4_14b": return 14.0; case "moonlight16": return 16.0;
            default: return 0;
        }
    }
    static String chosenLabel(Context c) { M m = byId(chosenLlm(c)); return m == null ? "" : m.label; }

    static M byId(String id) { for (M m : MODELS) if (m.id.equals(id)) return m; return null; }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE); }
    static File root(Context c) { return new File(c.getApplicationContext().getFilesDir(), "ai"); }
    static File fileOf(Context c, M m) { return new File(root(c), m.kind.equals("tar") ? "moonshine-ar" : m.id + ".gguf"); }
    static boolean installed(Context c, M m) {
        File f = fileOf(c, m);
        return m.kind.equals("tar") ? new File(f, ".ok").exists() && new File(f, "tokens.txt").exists() : f.exists() && f.length() > 1000000;
    }

    /** "online" (default, Gemini, only when he chose it) or "offline" (nothing leaves the phone). One explicit choice, never a silent fallback. */
    static boolean offlineMode(Context c) { return "offline".equals(prefs(c).getString("ph_mode", "online")); }
    /** What Phoenix really uses for this turn: offline when he chose offline, or when online was chosen but there is no internet and the offline models are ready (his explicit choice, the "auto offline" switch). Never goes to the cloud from here. */
    static boolean useOffline(Context c) {
        if (offlineMode(c)) return true;
        return prefs(c).getBoolean("ph_autooff", true) && !OfflineVoice.online(c) && ready(c);
    }
    static boolean bargeInOn(Context c) { return prefs(c).getBoolean("ph_bargein", true); }
    static void setMode(Context c, String m) { prefs(c).edit().putString("ph_mode", m).apply(); }
    static String chosenLlm(Context c) {
        String s = prefs(c).getString("off_llm", "llm05");
        if (byId(s) != null && installed(c, byId(s))) return s;
        for (M m : MODELS) if (m.kind.equals("gguf") && installed(c, m)) return m.id; // chosen one was deleted: use another one he has
        return byId(s) == null ? "llm05" : s;
    }
    /** True when id is an installed chat model (not asr / vision) and the CPU can run it. */
    static boolean llmReadyFor(Context c, String id) { M m = byId(id); return m != null && m.kind.equals("gguf") && !id.startsWith("v2") && !id.startsWith("v5") && paramsB(id) > 0 && installed(c, m) && cpuOk(); }
    static boolean llmReady(Context c) { M m = byId(chosenLlm(c)); return installed(c, m) && cpuOk(); }
    static boolean asrReady(Context c) { return installed(c, byId("asr")) && asrLibOk(); }
    static boolean ready(Context c) { return llmReady(c) && asrReady(c); }

    static boolean cpuOk() {
        try {
            if (android.os.Build.SUPPORTED_64_BIT_ABIS.length == 0) return false;
            java.io.BufferedReader r = new java.io.BufferedReader(new java.io.FileReader("/proc/cpuinfo"));
            String l; while ((l = r.readLine()) != null) if (l.startsWith("Features") && l.contains("asimddp")) { r.close(); return true; }
            r.close();
        } catch (Throwable ignored) {}
        return false;
    }
    private static Boolean asrLib, llmLib;
    static synchronized boolean asrLibOk() {
        if (asrLib == null) { try { System.loadLibrary("onnxruntime"); System.loadLibrary("sherpa-onnx-c-api"); System.loadLibrary("phx_asr"); asrLib = true; } catch (Throwable t) { asrLib = false; } }
        return asrLib;
    }
    static synchronized boolean llmLibOk() {
        if (llmLib == null) { try { System.loadLibrary("phx_llm"); llmLib = cpuOk(); } catch (Throwable t) { llmLib = false; } }
        return llmLib;
    }

    // ---------- download (ModelDl does the work: parallel, pause/resume, hash check) ----------
    static volatile String note = "";
    static File partOf(Context c, M m) { return new File(root(c), m.id + ".dl"); }
    static String busyId() { for (M m : MODELS) if (ModelDl.active("ai:" + m.id)) return m.id; return ""; }
    static int progress() { ModelDl.S s = ModelDl.state("ai:" + busyId()); return s == null ? 0 : s.progress; }

    static void download(final Context ctx0, final String id) {
        final Context ctx = ctx0.getApplicationContext();
        final M m = byId(id);
        if (m == null) return;
        ModelDl.start(ctx, "ai:" + id, m.url, m.sha, m.mb, partOf(ctx, m), new ModelDl.Finisher() { @Override public void finish(File arch) throws Exception {
            File dst = fileOf(ctx, m);
            if (m.kind.equals("tar")) {
                File dir = new File(root(ctx), dst.getName() + ".part");
                OfflineVoice.deleteAll(dir);
                try {
                    ModelDl.extractTar(arch, dir);
                    if (!new File(dir, "tokens.txt").exists() || !new File(dir, "encoder_model.ort").exists() || !new File(dir, "decoder_model_merged.ort").exists()) throw new Exception("ملفات النموذج ناقصة");
                    new File(dir, ".ok").createNewFile();
                    OfflineVoice.deleteAll(dst);
                    if (!dir.renameTo(dst)) throw new Exception("تعذر حفظ النموذج");
                } catch (Exception e) { OfflineVoice.deleteAll(dir); throw e; }
            } else {
                OfflineVoice.deleteAll(dst);
                if (!arch.renameTo(dst)) throw new Exception("تعذر حفظ النموذج");
                if (m.kind.equals("gguf") && !prefs(ctx).contains("off_llm")) prefs(ctx).edit().putString("off_llm", m.id).apply();
            }
        } }, m.label, m.kind.equals("tar") ? 2.2 : 1.1);
    }

    static void delete(Context c, String id) {
        M m = byId(id); if (m == null) return;
        release();
        OfflineVoice.deleteAll(fileOf(c, m));
        OfflineVoice.deleteAll(partOf(c, m));
    }

    // ---------- models in memory ----------
    private static final Object LOCK = new Object();
    private static long llm, asr; private static String llmId = "";
    private static int llmNctx = 0;
    static void release() {
        synchronized (LOCK) {
            try { if (llm != 0) Native.llmFree(llm); } catch (Throwable ignored) {}
            try { if (asr != 0) Native.asrFree(asr); } catch (Throwable ignored) {}
            llm = 0; asr = 0; llmId = "";
        }
    }

    // ---------- listening ----------
    private static volatile boolean stopRec;
    static void stopRecording() { stopRec = true; }

    /** Records one utterance (16 kHz) until he stops talking. Returns null when nothing was said. Blocking. */
    static float[] record(Context ctx, float[] level) {
        stopRec = false;
        final int sr = 16000;
        int min = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
        AudioRecord ar = null;
        try {
            ar = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, sr));
            if (ar.getState() != AudioRecord.STATE_INITIALIZED) return null;
            ar.startRecording();
            short[] buf = new short[sr / 10]; // 100 ms
            java.io.ByteArrayOutputStream pcm = new java.io.ByteArrayOutputStream();
            double noise = 0; int calib = 0; boolean started = false; int silentChunks = 0, chunks = 0;
            long t0 = System.currentTimeMillis();
            while (!stopRec && System.currentTimeMillis() - t0 < 16000) {
                int n = ar.read(buf, 0, buf.length);
                if (n <= 0) break;
                double e = 0; for (int i = 0; i < n; i++) e += (double) buf[i] * buf[i];
                double rms = Math.sqrt(e / n);
                float lvl = (float) Math.max(0, Math.min(1, rms / 4000.0)); if (level != null) level[0] = lvl; PhoenixScreen.level = lvl;
                chunks++;
                if (calib < 3) { noise = Math.max(noise, rms); calib++; }
                double thr = Math.max(500, noise * 3);
                boolean loud = calib >= 3 && rms > thr;
                if (!started) {
                    if (loud) started = true;
                    else if (System.currentTimeMillis() - t0 > 7000) return null; // nobody spoke
                    if (!started) { // keep a little lead-in
                        if (pcm.size() > 16000) { byte[] all = pcm.toByteArray(); pcm.reset(); pcm.write(all, all.length - 8000, 8000); }
                    }
                }
                for (int i = 0; i < n; i++) { pcm.write(buf[i] & 0xff); pcm.write((buf[i] >> 8) & 0xff); }
                if (started) { if (loud) silentChunks = 0; else if (++silentChunks >= 12) break; } // 1.2 s of quiet ends the turn
            }
            if (!started) return null;
            byte[] b = pcm.toByteArray();
            float[] f = new float[b.length / 2];
            for (int i = 0; i < f.length; i++) f[i] = (short) ((b[2 * i] & 0xff) | (b[2 * i + 1] << 8)) / 32768f;
            return f.length < 4000 ? null : f;
        } catch (Throwable t) { return null; }
        finally { try { if (ar != null) { ar.stop(); ar.release(); } } catch (Throwable ignored) {} }
    }

    /** Offline speech to text. Blocking, slow on first call (loads the model). Returns "" when nothing was recognised. */
    static String transcribe(Context ctx, float[] pcm) throws Exception {
        if (!asrReady(ctx)) throw new Exception("نموذج فهم الكلام غير جاهز");
        synchronized (LOCK) {
            if (asr == 0) {
                File d = fileOf(ctx, byId("asr"));
                asr = Native.asrCreate(new File(d, "encoder_model.ort").getPath(), new File(d, "decoder_model_merged.ort").getPath(), new File(d, "tokens.txt").getPath(), Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 2);
                if (asr == 0) throw new Exception("تعذر تشغيل نموذج الكلام");
            }
            byte[] r = Native.asrDecode(asr, pcm, 16000);
            String t = r == null ? "" : new String(r, "UTF-8");
            return t.replaceAll("[\\u064B-\\u065F\\u0670\\u0640]", "").trim(); // drop the diacritics, the chat and the command matcher do not need them
        }
    }

    // ---------- barge-in ----------
    /** Watches the mic while Phoenix talks. Calls onVoice once when he clearly starts speaking. Stop it with stop.set(true). */
    static void watchVoice(final Context ctx, final java.util.concurrent.atomic.AtomicBoolean stop, final Runnable onVoice) {
        new Thread(new Runnable() { @Override public void run() {
            AudioRecord ar = null; android.media.audiofx.AcousticEchoCanceler aec = null; android.media.audiofx.NoiseSuppressor ns = null;
            try {
                int sr = 16000;
                int min = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                ar = new AudioRecord(MediaRecorder.AudioSource.VOICE_COMMUNICATION, sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, sr));
                if (ar.getState() != AudioRecord.STATE_INITIALIZED) return;
                try { if (android.media.audiofx.AcousticEchoCanceler.isAvailable()) { aec = android.media.audiofx.AcousticEchoCanceler.create(ar.getAudioSessionId()); if (aec != null) aec.setEnabled(true); } } catch (Throwable ignored) {}
                try { if (android.media.audiofx.NoiseSuppressor.isAvailable()) { ns = android.media.audiofx.NoiseSuppressor.create(ar.getAudioSessionId()); if (ns != null) ns.setEnabled(true); } } catch (Throwable ignored) {}
                ar.startRecording();
                short[] buf = new short[sr / 10];
                long t0 = System.currentTimeMillis(); int loud = 0;
                while (!stop.get()) {
                    int n = ar.read(buf, 0, buf.length);
                    if (n <= 0) break;
                    if (System.currentTimeMillis() - t0 < 800) continue; // ignore the first moment: its own voice starting
                    double e = 0; for (int i = 0; i < n; i++) e += (double) buf[i] * buf[i];
                    double rms = Math.sqrt(e / n);
                    loud = rms > (aec != null ? 2500 : 4500) ? loud + 1 : 0; // without echo cancelling the bar is higher, so its own voice triggers less often
                    if (loud >= 3) { onVoice.run(); break; }
                }
            } catch (Throwable ignored) {
            } finally {
                try { if (aec != null) aec.release(); } catch (Throwable ignored) {}
                try { if (ns != null) ns.release(); } catch (Throwable ignored) {}
                try { if (ar != null) { ar.stop(); ar.release(); } } catch (Throwable ignored) {}
            }
        } }).start();
    }

    // ---------- chat ----------
    interface Sink { void sentence(String s); }

    /** Like chat(), but hands every finished sentence to sink while the model is still writing. Returns the full text. */
    static String chatStream(Context ctx, List<String[]> history, String userText, final Sink sink) throws Exception {
        if (!llmReady(ctx)) throw new Exception("نموذج المحادثة غير جاهز (نزّله من الإعدادات)");
        if (!llmLibOk()) throw new Exception("المعالج ما بيدعم النموذج المحلي");
        synchronized (LOCK) {
            String want = chosenLlm(ctx);
            if (llm == 0 || !want.equals(llmId)) {
                if (llm != 0) { Native.llmFree(llm); llm = 0; }
                llm = Native.llmLoad(fileOf(ctx, byId(want)).getPath(), 2048, Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3);
                if (llm == 0) throw new Exception("تعذر تحميل النموذج (ذاكرة الجهاز؟)");
                llmId = want; llmNctx = 2048;
            }
            int n = history.size() + 2;
            String[] roles = new String[n], cs = new String[n];
            roles[0] = "system"; cs[0] = SYSTEM + LocalMemory.promptBlock(ctx) + (thinker(want) ? " /no_think" : "");
            for (int i = 0; i < history.size(); i++) { roles[i + 1] = history.get(i)[0]; cs[i + 1] = history.get(i)[1]; }
            roles[n - 1] = "user"; cs[n - 1] = userText;
            final StringBuilder cur = new StringBuilder(); final StringBuilder all = new StringBuilder();
            final StringBuilder raw = new StringBuilder(); final int[] em = {0};
            byte[] r = Native.llmChatStream(llm, roles, cs, maxTokens(want), 0.6f, new Native.Cb() { @Override public void piece(byte[] b) {
                try {
                    raw.append(new String(b, "UTF-8"));
                    String vis = visible(raw.toString());
                    if (vis.length() <= em[0]) return;
                    String t = vis.substring(em[0]).replaceAll("[*#`_>{}\\[\\]]+", ""); em[0] = vis.length();
                    cur.append(t); all.append(t);
                    int cut = -1;
                    for (int i = 0; i < cur.length(); i++) {
                        char c = cur.charAt(i);
                        boolean end = c == '.' || c == '!' || c == '?' || c == '؟' || c == '\n' || c == '؛';
                        if (end && i >= 8) cut = i + 1;
                    }
                    if (cut < 0 && cur.length() > 160) { int sp = cur.lastIndexOf(" "); cut = sp > 40 ? sp : cur.length(); }
                    if (cut > 0) { String s = cur.substring(0, cut).trim(); cur.delete(0, cut); if (s.length() > 1) sink.sentence(s); }
                } catch (Throwable ignored) {}
            } });
            String rest = cur.toString().trim();
            if (rest.length() > 1) sink.sentence(rest);
            String t = all.toString().trim();
            if (t.length() == 0 && r == null) throw new Exception("جواب فاضي");
            return t;
        }
    }

    /** Raw streaming for Mobile Code phase 2: same offline model and lock, but no sentence splitting and no markdown stripping (think blocks are still stripped). Streams visible deltas as they arrive. */
    interface RawSink { void piece(String s); }
    static String chatStreamRaw(Context ctx, String modelId, String system, String[] roles, String[] texts, int maxTok, float temp, final RawSink sink) throws Exception {
        boolean useOwn = modelId != null && modelId.length() > 0;
        if (useOwn ? !llmReadyFor(ctx, modelId) : !llmReady(ctx)) throw new Exception("no_model");
        if (!llmLibOk()) throw new Exception("no_cpu");
        synchronized (LOCK) {
            String want = useOwn ? modelId : chosenLlm(ctx);
            if (llm == 0 || !want.equals(llmId) || llmNctx < 4096) { // code prompts need a bigger window than voice chat
                if (llm != 0) { Native.llmFree(llm); llm = 0; }
                llm = Native.llmLoad(fileOf(ctx, byId(want)).getPath(), 4096, Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3);
                if (llm == 0) { llmId = ""; llmNctx = 0; throw new Exception("load_failed"); }
                llmId = want; llmNctx = 4096;
            }
            int n = roles.length + 1;
            String[] rs = new String[n], cs = new String[n];
            rs[0] = "system"; cs[0] = system + (thinker(want) ? " /no_think" : "");
            for (int i = 0; i < roles.length; i++) { rs[i + 1] = roles[i]; cs[i + 1] = texts[i]; }
            final StringBuilder all = new StringBuilder();
            final StringBuilder raw = new StringBuilder(); final int[] em = {0};
            byte[] r = Native.llmChatStream(llm, rs, cs, maxTok, temp, new Native.Cb() { @Override public void piece(byte[] b) {
                try {
                    raw.append(new String(b, "UTF-8"));
                    String vis = visible(raw.toString());
                    if (vis.length() <= em[0]) return;
                    String t = vis.substring(em[0]); em[0] = vis.length();
                    all.append(t); sink.piece(t);
                } catch (Throwable ignored) {}
            } });
            String t = all.toString();
            if (t.trim().length() == 0 && r == null) throw new Exception("empty_reply");
            return t;
        }
    }

    /** Reasoning models (Qwen3, Hermes 4, Moonlight does not) write <think>..</think> first. We ask for no thinking and still strip any block so it is never spoken or shown. */
    static boolean thinker(String id) { return id != null && (id.startsWith("qwen3") || id.startsWith("hermes4")); }
    static int maxTokens(String id) { return "r1qwen7".equals(id) ? 900 : thinker(id) ? 320 : 200; } // R1 writes a long <think> block first
    static String visible(String raw) {
        StringBuilder o = new StringBuilder(); int i = 0;
        while (i < raw.length()) {
            int a = raw.indexOf("<think>", i);
            if (a < 0) { o.append(raw, i, raw.length()); break; }
            o.append(raw, i, a);
            int b = raw.indexOf("</think>", a);
            if (b < 0) return o.toString().trim().isEmpty() ? "" : o.toString();
            i = b + 8;
        }
        String r = o.toString();
        for (int k = 6; k >= 1; k--) if (r.endsWith("<think>".substring(0, k))) { r = r.substring(0, r.length() - k); break; }
        return r.replaceFirst("^\\s+", "");
    }
    static final String SYSTEM = "أنت فينكس، مساعد صوتي بيحكي بالعربية البسيطة. جاوب بجملة أو جملتين قصيرتين، بدون قوائم ولا رموز. إذا ما بتعرف قول ما بعرف. ما بتقدر تنفذ أي شي على الجوال، بس بتجاوب.";

    /** Blocking. Text only. Throws with a short readable reason. */
    static String chat(Context ctx, List<String[]> history, String userText) throws Exception { return chat(ctx, history, userText, chosenLlm(ctx)); }

    static String chat(Context ctx, List<String[]> history, String userText, String want) throws Exception {
        if (!installed(ctx, byId(want))) throw new Exception("نموذج المحادثة غير جاهز (نزّله من الإعدادات)");
        if (!llmLibOk()) throw new Exception("المعالج ما بيدعم النموذج المحلي");
        synchronized (LOCK) {
            if (llm == 0 || !want.equals(llmId)) {
                if (llm != 0) { Native.llmFree(llm); llm = 0; }
                llm = Native.llmLoad(fileOf(ctx, byId(want)).getPath(), 2048, Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3);
                if (llm == 0) throw new Exception("تعذر تحميل النموذج (ذاكرة الجهاز؟)");
                llmId = want; llmNctx = 2048;
            }
            int n = history.size() + 2;
            String[] roles = new String[n], cs = new String[n];
            roles[0] = "system"; cs[0] = SYSTEM + LocalMemory.promptBlock(ctx) + (thinker(want) ? " /no_think" : "");
            for (int i = 0; i < history.size(); i++) { roles[i + 1] = history.get(i)[0]; cs[i + 1] = history.get(i)[1]; }
            roles[n - 1] = "user"; cs[n - 1] = userText;
            byte[] r = Native.llmChat(llm, roles, cs, maxTokens(want), 0.6f);
            String t = r == null ? "" : visible(new String(r, "UTF-8")).replaceAll("[*#`_>{}\\[\\]]+", "").trim();
            if (t.length() == 0) throw new Exception("جواب فاضي");
            return t;
        }
    }
}
