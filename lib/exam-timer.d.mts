export function elapsedSeconds(startedAt: number, now?: number): number;
export function remainingSeconds(deadline: number, now?: number): number;
export function durationFromDeadline(sessionLimit: number, deadline: number, now?: number): number;
export function claimAutoSubmit(guard: { current: boolean }, eligible: boolean): boolean;
export function claimSubmission(guard: { current: boolean }): boolean;
