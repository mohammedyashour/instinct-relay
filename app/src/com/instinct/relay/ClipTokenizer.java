package com.instinct.relay;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** CLIP byte-pair tokenizer (the one Stable Diffusion and SDXL use) read from vocab.json and merges.txt. Pure Java, no native code. */
final class ClipTokenizer {
    static final int BOS = 49406, EOS = 49407, LEN = 77;
    private final Map<String, Integer> vocab = new HashMap<String, Integer>(70000);
    private final Map<String, Integer> ranks = new HashMap<String, Integer>(50000);
    private final String[] byteChar = new String[256];
    private final Map<String, int[]> cache = new HashMap<String, int[]>();
    private static final Pattern PAT = Pattern.compile("<\\|startoftext\\|>|<\\|endoftext\\|>|'s|'t|'re|'ve|'m|'ll|'d|\\p{L}+|\\p{N}|[^\\s\\p{L}\\p{N}]+");

    ClipTokenizer(File vocabJson, File mergesTxt) throws Exception {
        StringBuilder sb = new StringBuilder();
        BufferedReader r = new BufferedReader(new InputStreamReader(new FileInputStream(vocabJson), StandardCharsets.UTF_8));
        try { char[] b = new char[1 << 16]; int n; while ((n = r.read(b)) > 0) sb.append(b, 0, n); } finally { r.close(); }
        JSONObject j = new JSONObject(sb.toString());
        Iterator<String> it = j.keys();
        while (it.hasNext()) { String k = it.next(); vocab.put(k, j.getInt(k)); }
        BufferedReader m = new BufferedReader(new InputStreamReader(new FileInputStream(mergesTxt), StandardCharsets.UTF_8));
        try {
            String line; int rank = 0; boolean first = true;
            while ((line = m.readLine()) != null) {
                if (first) { first = false; if (line.startsWith("#version")) continue; }
                if (line.length() == 0) continue;
                ranks.put(line, rank++);
            }
        } finally { m.close(); }
        // GPT-2 / CLIP bytes_to_unicode
        List<Integer> bs = new ArrayList<Integer>();
        for (int i = '!'; i <= '~'; i++) bs.add(i);
        for (int i = 0xA1; i <= 0xAC; i++) bs.add(i);
        for (int i = 0xAE; i <= 0xFF; i++) bs.add(i);
        boolean[] have = new boolean[256];
        for (int b : bs) { have[b] = true; byteChar[b] = new String(Character.toChars(b)); }
        int extra = 0;
        for (int b = 0; b < 256; b++) if (!have[b]) { byteChar[b] = new String(Character.toChars(256 + extra)); extra++; }
        if (!vocab.containsKey("<|startoftext|>") || vocab.get("<|startoftext|>") != BOS) throw new Exception("bad_vocab");
    }

    private int[] bpe(String token) {
        int[] c = cache.get(token);
        if (c != null) return c;
        byte[] raw = token.getBytes(StandardCharsets.UTF_8);
        List<String> w = new ArrayList<String>();
        for (int i = 0; i < raw.length; i++) w.add(byteChar[raw[i] & 0xFF]);
        w.set(w.size() - 1, w.get(w.size() - 1) + "</w>");
        while (w.size() > 1) {
            int best = Integer.MAX_VALUE; String bp = null;
            for (int i = 0; i + 1 < w.size(); i++) {
                Integer rk = ranks.get(w.get(i) + " " + w.get(i + 1));
                if (rk != null && rk < best) { best = rk; bp = w.get(i) + " " + w.get(i + 1); }
            }
            if (bp == null) break;
            int sp = bp.indexOf(' '); String a = bp.substring(0, sp), b = bp.substring(sp + 1);
            List<String> nw = new ArrayList<String>();
            int i = 0;
            while (i < w.size()) {
                if (i + 1 < w.size() && w.get(i).equals(a) && w.get(i + 1).equals(b)) { nw.add(a + b); i += 2; }
                else { nw.add(w.get(i)); i++; }
            }
            w = nw;
        }
        int[] out = new int[w.size()];
        for (int i = 0; i < out.length; i++) { Integer id = vocab.get(w.get(i)); out[i] = id == null ? EOS : id; }
        cache.put(token, out);
        return out;
    }

    /** BOS + tokens + EOS, cut to 77, padded with padId. */
    int[] encode(String text, int padId) {
        String t = text.trim().replaceAll("\\s+", " ").toLowerCase(java.util.Locale.ROOT);
        List<Integer> ids = new ArrayList<Integer>();
        ids.add(BOS);
        Matcher m = PAT.matcher(t);
        while (m.find()) {
            for (int id : bpe(m.group())) { if (ids.size() >= LEN - 1) break; ids.add(id); }
            if (ids.size() >= LEN - 1) break;
        }
        ids.add(EOS);
        int[] out = new int[LEN];
        for (int i = 0; i < LEN; i++) out[i] = i < ids.size() ? ids.get(i) : padId;
        return out;
    }
}
