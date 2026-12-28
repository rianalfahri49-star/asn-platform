# Stage 2 — Browser visual QA report

**Date:** 28 December 2026  
**Environment:** Vercel preview `suksescpns-opyg0j3vu-rokok-sin.vercel.app`  
**Deployment commit:** `a049c4083cf61afa8bce7814504821e586a905d4`  
**Mode:** Read-only, signed-out application user; Vercel deployment protection passed using an already-connected browser session.  
**Viewport:** Desktop, approximately 1366×768 (exact pixel dimensions not exposed by browser tooling). Mobile viewport could not be set; no mobile coverage is claimed.

## Results

| Journey | Result | Observation |
|---|---|---|
| Landing page `/` | PASS | Hero, nav, primary CTAs, feature/material/CAT sections render. No visible clipping, overlap, horizontal scrollbar or runtime error. |
| `/materi` | PASS | Page headings, TWK/TIU/TKP topic cards, article list and closing CTA render. No visible layout defect. |
| `/latihan` | PASS (guest view) | Subtest filters and login prompt render. Start button was not activated because it would enter an authenticated flow/session. |
| `/simulasi` | PASS (guest view) | Exam-preparation card and login prompt render. Start simulation was not activated. |
| `/peringkat` | PASS | Consent disclaimer and leaderboard row render without visible overflow in tested desktop viewport. |
| Authenticated account/actions | BLOCKED / NOT TESTED | No application login, private dashboard, CAT attempt, or writes were authorized in this read-only pass. |

## Evidence URLs

- Landing: https://suksescpns-opyg0j3vu-rokok-sin.vercel.app/
- Materials: https://suksescpns-opyg0j3vu-rokok-sin.vercel.app/materi
- Practice: https://suksescpns-opyg0j3vu-rokok-sin.vercel.app/latihan
- CAT simulation: https://suksescpns-opyg0j3vu-rokok-sin.vercel.app/simulasi
- Leaderboard: https://suksescpns-opyg0j3vu-rokok-sin.vercel.app/peringkat

## Interpretation

- The prior static finding that the leaderboard might overflow is **not reproduced in this desktop viewport**. It remains unverified on mobile/narrow widths.
- No visible layout defect was found in the five public routes in this desktop pass.
- This run does not certify accessibility: no keyboard-only, contrast, screen-reader, zoom, reduced-motion, or mobile touch-target test was performed.
- This run does not test authenticated CAT/practice flows, admin routes, payments, Supabase write paths, or APK behavior.
- The green/jade design-token mismatch remains a design-system consistency finding from source review; it was not resolved by visual QA.

## Safety and cleanup

- No account was created, no form submitted, no application record changed, and no Vercel setting changed.
- No cleanup required.
- Production remains NO-GO until separate P0/P1 release criteria pass.

**Status:** Desktop public-route visual QA PARTIALLY COMPLETE; mobile, accessibility and authenticated journey coverage remain open.
