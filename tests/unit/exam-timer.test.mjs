import test from "node:test";
import assert from "node:assert/strict";
import { elapsedSeconds, remainingSeconds, durationFromDeadline } from "../../lib/exam-timer.mjs";

test("elapsed time uses wall-clock time rather than interval ticks", () => {
  assert.equal(elapsedSeconds(10_000, 16_500), 6);
  assert.equal(elapsedSeconds(10_000, 10_000), 0);
  assert.equal(elapsedSeconds(10_000, 9_000), 0);
});

test("remaining CAT time rounds up partial seconds and never becomes negative", () => {
  assert.equal(remainingSeconds(20_000, 18_500), 2);
  assert.equal(remainingSeconds(20_000, 20_000), 0);
  assert.equal(remainingSeconds(20_000, 21_000), 0);
});

test("CAT duration is derived from absolute deadline and bounded by session limit", () => {
  assert.equal(durationFromDeadline(3_600, 20_000, 18_500), 3_598);
  assert.equal(durationFromDeadline(3_600, 20_000, 20_000), 3_600);
  assert.equal(durationFromDeadline(3_600, 20_000, 25_000), 3_600);
});
