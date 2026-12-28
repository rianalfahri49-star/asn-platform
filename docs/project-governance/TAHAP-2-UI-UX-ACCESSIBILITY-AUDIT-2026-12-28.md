# Stage 2 — UI/UX and accessibility static audit

**Audit date:** 28 December 2026  
**Repository:** `rianalfahri49-star/asn-platform`  
**Branch:** `audit/stage2-ui-ux-accessibility`  
**Scope:** Static source review of Website User, Website Admin, APK User, and APK Admin. No application code changed.

## Executive summary

This is a source-level audit, not a visual/device acceptance test. The source confirms several usable responsive patterns and a generally blue admin visual system, but there are cross-product consistency and accessibility risks requiring remediation and runtime validation.

### Findings

| ID | Priority | Product | Finding | Evidence | Recommendation |
|---|---|---|---|---|---|
| UX-01 | P2 | Website User | Landing page uses a celadon/green visual identity, while project design baseline requires dominant blue. | `app/globals.css` defines `.celadon-home` jade/green palette; `app/page.tsx` applies it to the whole home page. | Align landing-page tokens with approved blue enterprise design system after Master design approval. |
| UX-02 | P2 | APK User | Native Android app uses green/earth-tone palette rather than the dominant-blue system used by admin and the project baseline. | `MainActivity.kt` defines green, pale-green and earth-tone colors. | Unify design tokens with approved blue palette; preserve contrast and semantic status colors. |
| UX-03 | P2 | Website User | Leaderboard uses a fixed four-column grid with fixed widths that may overflow on narrow screens. | `app/peringkat/page.tsx` uses `grid-cols-[60px_1fr_110px_100px]` without a narrow-screen alternate layout or horizontal scroll wrapper. | Test at 320/360px widths; use a responsive card/stacked layout or accessible horizontal scrolling. |
| UX-04 | P2 | Website User | Root global CSS imports Google Fonts through CSS `@import`, while body defaults to Arial and the imported families are scoped only to selected components. This can cause inconsistent typography and an extra render-blocking font request. | `app/globals.css` imports Albert Sans/Outfit; body font family remains Arial. | Use framework font optimization and a consistent typography token after design review. |
| UX-05 | P2 | Website Admin | Admin Web entry currently exposes a single dense question-management page; source-level review shows forms, CSV import/export and question list combined. | `app/admin/page.tsx` includes auth, CRUD, CSV parsing and list state in one client page. | Split workflows into clear navigation/sections and validate keyboard/focus behavior; do not change admin auth/OTP contract as part of visual refactor. |
| UX-06 | P2 | APK Admin | Flutter admin screens use blue Material 3 theme, constrained login width, scrollable login/OTP, refreshable dashboard and paginated student list. This is a positive baseline, but screen-reader/large-text and compact-width behavior were not device-tested. | `apps/admin_mobile/lib/theme/app_theme.dart`, login/OTP/dashboard/student screens on `feat/admin-mobile-flutter`. | Keep blue tokens; run accessibility guideline checks, large text and small-device widget tests. |
| UX-07 | P2 | All products | No screenshot-based cross-product comparison, contrast scan, keyboard-only walkthrough, TalkBack/VoiceOver run, or 320px viewport test was performed in this audit. | No browser/device runtime session was executed. | Treat UI/UX and accessibility acceptance as pending until runtime test evidence is attached. |
| UX-08 | P1 | Website User CAT | Practice and CAT pages still maintain client-side timers and submit client-supplied elapsed duration through legacy action paths. | `app/latihan/page.tsx` increments local `seconds`; `app/simulasi/page.tsx` decrements local `remaining` and passes elapsed time to `submitExamAction`. | Track under P0/P1 CAT contract migration; do not represent as a visual-only issue. Use the server-authoritative session contract for accepted CAT behavior. |

## Product-by-product observations

### Website User

- The landing page has semantic navigation labels, a mobile menu using `details/summary`, and responsive container sizing.
- Login form uses labels, required email/password fields, status messaging, and disabled loading state.
- Study materials use responsive grid breakpoints and clear content hierarchy.
- The leaderboard fixed-width columns are a likely small-screen overflow risk and require viewport testing.
- CAT and practice timer behavior remains a separate functional/integrity concern.

### Website Admin

- Admin route metadata sets `robots: noindex,nofollow`.
- The current page checks `app_metadata.role === admin` in the client and performs question CRUD/import/export.
- Client-side role visibility is not a security boundary; authorization must remain enforced by server/RLS/RPC and the OTP release gate.
- Dense single-page content administration may be difficult on small screens and for keyboard users. No runtime visual verification was performed.

### APK User

- The native Kotlin app uses programmatic Android Views and a green/earth-tone palette.
- The current app state includes a local 110-minute timer; the CAT session state is not persisted as a server-authoritative session cache.
- Static code review cannot establish TalkBack labels, touch target dimensions, font scaling, or layout behavior on actual devices. A device test is required.

### APK Admin

- The inspected Flutter branch is `feat/admin-mobile-flutter`; it is separate from `main` and must not be merged wholesale without branch/path reconciliation.
- Theme uses Material 3 with blue primary, light surface, and clear typography.
- Login and OTP screens are scrollable and width-constrained; student directory uses paginated loading and a bottom sheet for details.
- README states server OTP secrets/domain and coordinated SQL/Edge Function activation remain owner-gated. This audit does not certify live OTP operation.

## Accessibility review — source-level only

Positive signals:
- Several web forms use native labels and required inputs.
- Buttons generally have visible text; icon-only Flutter controls inspected include tooltips in key dashboard actions.
- Admin Flutter uses Material 3 input decoration and scrollable auth forms.
- Website page structure uses headings and semantic navigation in several inspected routes.

Open validation items:
1. Verify color contrast for muted text, jade buttons, status badges and disabled states.
2. Verify keyboard focus visibility and logical tab order for desktop web.
3. Verify 200% browser zoom and 320px CSS viewport without horizontal overflow.
4. Verify screen-reader names for icon-only controls, mobile menu, dynamic status messages and question navigation.
5. Verify Android TalkBack, 48dp touch targets, font scaling, landscape mode and keyboard overlap.
6. Verify focus restoration after dialogs, bottom sheets, CSV upload and OTP errors.
7. Verify reduced-motion preference for transitions and animated loading states.

## Validation performed

- Read source files from GitHub default branch `main` for Website User/Admin and native APK User.
- Read APK Admin UI sources from `feat/admin-mobile-flutter` without merging or rebasing that branch.
- No browser visual session, emulator/device run, automated accessibility scan, screenshot diff, build, or E2E was executed.
- No code, CSS, theme, auth, database, RPC, RLS, or Production configuration was changed.

## Recommended remediation order

1. P1: keep CAT timer/server-session issue with the existing CAT P0 workstream; do not release until accepted.
2. P2: agree a single blue design-token baseline with Master Chat, then align Website User and APK User.
3. P2: fix/verify leaderboard mobile layout.
4. P2: split or simplify the dense Website Admin content workflow without touching authorization contracts.
5. P2: add viewport, keyboard, contrast and screen-reader test coverage across all four clients.
6. P2: run actual emulator/browser acceptance and attach evidence before closing UI/UX checklist items.

## Decision

**UI/UX and accessibility audit: PARTIALLY COMPLETE (static source review only).**  
No product is declared visually accepted. Remediation requires owner review and runtime evidence. Production and release gates are unchanged.
