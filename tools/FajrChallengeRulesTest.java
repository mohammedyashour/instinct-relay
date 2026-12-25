package com.instinct.relay;

import java.util.Random;

/** Run directly on a JVM. These checks cover rules, not Android touch dispatch or the lock screen. */
public final class FajrChallengeRulesTest {
    public static void main(String[] args) {
        checkPlacements();
        int generated = 0;
        for (int level = 0; level < 3; level++) {
            FajrChallengeRules.Swipe swipe = new FajrChallengeRules.Swipe(level);
            check(!swipe.record(0, 0, 200), "tap counted");
            check(!swipe.record(150, 0, 200), "wrong direction counted");
            check(!swipe.record(-95, 0, 200), "short swipe counted");
            check(!swipe.record(-140, 100, 200), "diagonal swipe counted");
            check(!swipe.record(-140, 0, 0) && !swipe.record(Float.NaN, 0, 200), "invalid input counted");
            for (int i = 1; i <= 2 + level; i++) {
                check(swipe.record(-140, 30, 200) && swipe.count() == i, "valid swipe missed");
                check(swipe.complete() == (i == 2 + level), "wrong completion threshold");
            }
            check(!swipe.record(-140, 0, 200), "completed swipe counted twice");
            for (int seed = 0; seed < 96; seed++) {
                FajrChallengeRules.Sudoku game = new FajrChallengeRules.Sudoku(level, new Random(seed));
                int[] clues = new int[16], answer = new int[16];
                int holes = 0, editable = -1;
                for (int j = 0; j < 16; j++) {
                    clues[j] = game.cell(j);
                    if (!game.given(j)) { holes++; editable = j; }
                    else check(!game.fill(j, 0) && game.cell(j) == clues[j], "given clue changed");
                }
                check(holes == 6 + 2 * level && !game.complete() && !game.solved(), "bad initial puzzle");
                check(!game.fill(-1, 1) && !game.fill(16, 1) && !game.fill(editable, 5), "invalid entry accepted");
                check(countSolutions(clues, answer) == 1, "ambiguous or impossible Sudoku");
                for (int i = 0; i < 16; i++) if (!game.given(i)) check(game.fill(i, answer[i]), "valid entry rejected");
                check(game.complete() && game.solved(), "known solution did not pass");
                check(game.fill(editable, (answer[editable] % 4) + 1) && game.complete() && !game.solved(), "wrong solution passed");
                check(game.fill(editable, answer[editable]) && game.solved(), "correction didn't pass");
                generated++;
            }
        }
        System.out.println("Swipe rules passed at all 3 levels; " + generated + " generated Sudoku puzzles verified unique and solvable.");
    }

    private static void checkPlacements() {
        Random random = new Random(7);
        for (int initial : new int[]{-1, 0, 1, 2, 100}) {
            int previous = initial;
            boolean[] seen = new boolean[3];
            for (int ring = 0; ring < 1000; ring++) {
                int next = FajrChallengeRules.Placement.nextSlot(previous, random);
                check(next >= 0 && next < 3 && next != previous, "consecutive layout repeated");
                seen[next] = true;
                FajrChallengeRules.Placement first = new FajrChallengeRules.Placement(next);
                FajrChallengeRules.Placement reopened = new FajrChallengeRules.Placement(next);
                check(first.topDp == reopened.topDp && first.leftDp == reopened.leftDp
                        && first.rightDp == reopened.rightDp, "ring layout moved on reopen");
                if (previous >= 0 && previous < 3) {
                    FajrChallengeRules.Placement before = new FajrChallengeRules.Placement(previous);
                    check(Math.abs(first.topDp - before.topDp) >= 64, "control position did not move enough");
                }
                previous = next;
            }
            check(seen[0] && seen[1] && seen[2], "layout never selected");
        }
        System.out.println("5,000 Fajr ring transitions passed; controls don't repeat and same-ring coordinates stay stable.");
    }

    private static int countSolutions(int[] board, int[] answer) {
        int i = 0;
        while (i < 16 && board[i] != 0) i++;
        if (i == 16) { System.arraycopy(board, 0, answer, 0, 16); return 1; }
        int row = i / 4, col = i % 4, total = 0;
        for (int x = 1; x <= 4; x++) {
            boolean valid = true;
            for (int j = 0; j < 4; j++) {
                if (board[row * 4 + j] == x || board[j * 4 + col] == x
                        || board[(row / 2 * 2 + j / 2) * 4 + col / 2 * 2 + j % 2] == x) valid = false;
            }
            if (!valid) continue;
            board[i] = x;
            total += countSolutions(board, answer);
            board[i] = 0;
            if (total > 1) break;
        }
        return total;
    }

    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
}
