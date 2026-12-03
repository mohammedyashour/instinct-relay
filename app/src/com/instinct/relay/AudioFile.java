package com.instinct.relay;

import android.content.Context;
import android.media.MediaCodec;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.net.Uri;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/** Decodes an audio file picked with the system picker to 16 kHz mono floats, entirely on the phone. */
public class AudioFile {
    static final int MAX_SECONDS = 180;

    /** Returns null when the file has no decodable audio track. Caps at MAX_SECONDS. Blocking: call from a background thread. */
    static float[] decode16k(Context ctx, Uri uri) throws Exception {
        MediaExtractor ex = new MediaExtractor();
        MediaCodec codec = null;
        try {
            ex.setDataSource(ctx, uri, null);
            int track = -1; MediaFormat fmt = null;
            for (int i = 0; i < ex.getTrackCount(); i++) {
                MediaFormat f = ex.getTrackFormat(i);
                String mime = f.getString(MediaFormat.KEY_MIME);
                if (mime != null && mime.startsWith("audio/")) { track = i; fmt = f; break; }
            }
            if (track < 0) return null;
            ex.selectTrack(track);
            codec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME));
            codec.configure(fmt, null, null, 0);
            codec.start();
            int rate = fmt.containsKey(MediaFormat.KEY_SAMPLE_RATE) ? fmt.getInteger(MediaFormat.KEY_SAMPLE_RATE) : 16000;
            int ch = fmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT) ? fmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT) : 1;
            float[] mono = new float[16000 * 10]; int mn = 0;
            long maxSrc = (long) rate * MAX_SECONDS;
            long srcFrames = 0;
            MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
            boolean inDone = false, outDone = false;
            long deadline = System.currentTimeMillis() + 120000L;
            while (!outDone && srcFrames < maxSrc && System.currentTimeMillis() < deadline) {
                if (!inDone) {
                    int ib = codec.dequeueInputBuffer(10000);
                    if (ib >= 0) {
                        ByteBuffer b = codec.getInputBuffer(ib);
                        int n = ex.readSampleData(b, 0);
                        if (n < 0) { codec.queueInputBuffer(ib, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); inDone = true; }
                        else { codec.queueInputBuffer(ib, 0, n, ex.getSampleTime(), 0); ex.advance(); }
                    }
                }
                int ob = codec.dequeueOutputBuffer(info, 10000);
                if (ob == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    MediaFormat of = codec.getOutputFormat();
                    if (of.containsKey(MediaFormat.KEY_SAMPLE_RATE)) rate = of.getInteger(MediaFormat.KEY_SAMPLE_RATE);
                    if (of.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) ch = of.getInteger(MediaFormat.KEY_CHANNEL_COUNT);
                    maxSrc = (long) rate * MAX_SECONDS;
                } else if (ob >= 0) {
                    ByteBuffer out = codec.getOutputBuffer(ob);
                    out.order(ByteOrder.LITTLE_ENDIAN); out.position(info.offset); out.limit(info.offset + info.size);
                    java.nio.ShortBuffer sb = out.asShortBuffer();
                    int frames = sb.remaining() / Math.max(1, ch);
                    double step = rate / 16000.0;
                    // linear resample to 16 kHz while downmixing: output sample j sits at source position (mn + j) * step relative to the clip start
                    for (int f = 0; f < frames; f++) {
                        double pos = (double) (srcFrames + f);
                        // emit output samples whose source position falls in this frame
                        while (mn * step <= pos) {
                            if (mn >= mono.length) mono = java.util.Arrays.copyOf(mono, mono.length * 2);
                            float v = 0; for (int c2 = 0; c2 < ch; c2++) v += sb.get(f * ch + c2) / 32768f;
                            mono[mn++] = v / ch;
                        }
                    }
                    srcFrames += frames;
                    codec.releaseOutputBuffer(ob, false);
                    if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) outDone = true;
                }
            }
            return java.util.Arrays.copyOf(mono, mn);
        } finally {
            try { if (codec != null) { codec.stop(); codec.release(); } } catch (Throwable ignored) {}
            try { ex.release(); } catch (Throwable ignored) {}
        }
    }
}
