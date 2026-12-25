package com.instinct.relay;

import java.util.Random;

/** Offline rules for the Fajr alarm's swipe and mini-Sudoku challenges. */
final class FajrChallengeRules {
    private FajrChallengeRules() {}

    static final class Placement {
        private static final int COUNT = 3;
        final int slot;
        final int topDp;
        final int leftDp;
        final int rightDp;

        Placement(int slot) {
            this.slot = slot < 0 || slot >= COUNT ? 1 : slot;
            topDp = 12 + this.slot * 64;
            leftDp = (2 - this.slot) * 12;
            rightDp = this.slot * 12;
        }

        static int nextSlot(int previous, Random random) {
            if (previous < 0 || previous >= COUNT) return random.nextInt(COUNT);
            int slot = random.nextInt(COUNT - 1);
            return slot >= previous ? slot + 1 : slot;
        }
    }

    static final class Swipe {
        final int target;
        private int done;

        Swipe(int level) { target = 2 + level; }
        int count() { return done; }
        boolean complete() { return done >= target; }

        // A deliberate right-to-left stroke, not a tap, short drag, or vertical scroll.
        boolean record(float dx, float dy, float width) {
            if (complete() || !(width > 0) || !Float.isFinite(width)
                    || !Float.isFinite(dx) || !Float.isFinite(dy)
                    || -dx < width * 0.55f || -dx < Math.abs(dy) * 2) return false;
            done++;
            return true;
        }
    }

    static final class Sudoku {
        private static final int[] BASE = {1, 2, 3, 4, 3, 4, 1, 2, 2, 1, 4, 3, 4, 3, 2, 1};
        // Each clue pattern has one solution, verified independently in FajrChallengeRulesTest.
        private static final int[][] HOLES = {
            {0, 3, 5, 10, 12, 15},
            {0, 2, 5, 7, 8, 10, 13, 15},
            {0, 1, 3, 5, 6, 8, 10, 12, 13, 15}
        };
        private final int[] solution = new int[16];
        private final int[] cells = new int[16];
        private final boolean[] given = new boolean[16];

        Sudoku(int level, Random random) {
            int[] symbols = {0, 1, 2, 3, 4};
            for (int i = 4; i > 1; i--) {
                int j = random.nextInt(i) + 1;
                int tmp = symbols[i]; symbols[i] = symbols[j]; symbols[j] = tmp;
            }
            // Mirroring and transposition preserve the 2-by-2 blocks and solution uniqueness.
            boolean transpose = random.nextBoolean(), mirrorRows = random.nextBoolean(), mirrorCols = random.nextBoolean();
            for (int i = 0; i < 16; i++) {
                int r = i / 4, c = i % 4;
                if (transpose) { int tmp = r; r = c; c = tmp; }
                if (mirrorRows) r = 3 - r;
                if (mirrorCols) c = 3 - c;
                int original = r * 4 + c;
                solution[i] = symbols[BASE[original]];
                given[i] = true;
                for (int hole : HOLES[level]) if (hole == original) given[i] = false;
                if (given[i]) cells[i] = solution[i];
            }
        }

        int cell(int i) { return cells[i]; }
        boolean given(int i) { return given[i]; }
        boolean fill(int i, int value) {
            if (i < 0 || i >= 16 || given[i] || value < 0 || value > 4) return false;
            cells[i] = value;
            return true;
        }
        boolean complete() {
            for (int value : cells) if (value == 0) return false;
            return true;
        }
        boolean solved() { return java.util.Arrays.equals(cells, solution); }
    }
}
