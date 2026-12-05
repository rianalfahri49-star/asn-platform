/** @param {number} startedAt @param {number} [now] */
export function elapsedSeconds(startedAt, now = Date.now()) {
  return Math.max(0, Math.floor((now - startedAt) / 1000));
}

/** @param {number} deadline @param {number} [now] */
export function remainingSeconds(deadline, now = Date.now()) {
  return Math.max(0, Math.ceil((deadline - now) / 1000));
}

/** @param {number} sessionLimit @param {number} deadline @param {number} [now] */
export function durationFromDeadline(sessionLimit, deadline, now = Date.now()) {
  return Math.min(sessionLimit, Math.max(0, sessionLimit - remainingSeconds(deadline, now)));
}
