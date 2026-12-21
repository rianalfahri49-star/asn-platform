# Editorial QA findings — bank soal 800 item

**Audit date:** 21 December 2026  
**Scope:** source files on PR #10 head `6b2bfd738a62ef1131604cd0f099e7cca4e4cfdc`  
**Status:** structural validator passes; editorial/academic approval remains **NO-GO**.

This report records reproducible editorial defects found by parsing the source content. It does not certify legal accuracy, answer-key validity, psychometric quality, or equivalence to any official BKN question bank.

## 1. P0 — TWK-49–200: repeated option set

All 152 questions in `twk-pengayaan-batch-09-16.md` use the same five option sentences, with only their A–E positions rotated:

- “Mengikuti permintaan pihak yang paling berpengaruh agar proses segera selesai.”
- “Mendahulukan kepentingan kelompok sendiri meskipun merugikan pihak lain.”
- “Mengambil keputusan berdasarkan kebiasaan pribadi tanpa memeriksa aturan.”
- “Mengabaikan persoalan karena bukan tanggung jawab langsung Anda.”
- “Menetapkan langkah berdasarkan prinsip yang berlaku, kriteria objektif, penghormatan terhadap hak, dan pertanggungjawaban yang jelas.”

The key is rotated with the last sentence. This creates a predictable response pattern and does not provide plausible, context-specific distractors. The scenarios and topic labels vary, but the response set does not.

**Required correction:** rewrite all five options for each question, not merely shuffle them. Every distractor should represent a distinct and plausible misconception or flawed action in that specific scenario. Recheck that exactly one option is best, that the key matches, and that the explanation explains why the correct action is appropriate and why the most tempting distractor is inferior.

Affected range: **TWK-49 through TWK-200**.

## 2. P0 — SKB-85–200: generic explanation repeated

All 116 items in `skb-auditor-pengayaan-batch-08-17.md` use the same explanation:

> “Pilihan ini paling tepat karena menjaga objektivitas, kecukupan bukti, pengelolaan risiko, dan akuntabilitas sesuai konteks penugasan.”

This sentence does not explain the specific audit standard, evidence problem, ethical principle, audit stage, or why the selected option is better than the distractors. It is not an adequate item-level rationale for a technical auditor assessment.

**Required correction:** rewrite the explanation for each item against its actual scenario and key. Cite the applicable standard/regulation in the reviewer source when the item depends on a normative requirement. Avoid asserting a mandatory procedure without checking the currently applicable Indonesian Government Internal Audit Standards (Standar Audit Intern Pemerintah Indonesia), professional code, SPIP framework, and relevant regulation. Confirm whether each question tests planning, risk assessment, evidence, sampling, working papers, supervision, reporting, follow-up, fraud indicators, or ethics.

Affected range: **SKB-85 through SKB-200**.

## 3. P1 — TIU-181–200: figural stimulus and device accessibility

The last 20 TIU records are symbol-sequence items (TIU-181–200), rather than image-based figural matrices. Their stimuli use Unicode geometric symbols and arrows. This is structurally distinct from the earlier TIU verbal/numerical content.

**Required correction:** verify rendering across Android, iOS, and web fonts; check that symbol glyphs are distinguishable at small sizes and remain stable in the supported fonts. Review whether each sequence has exactly one defensible continuation and whether distractors are plausible. Consider replacing symbol-only prompts with authored vector/image stimuli only if the delivery system supports them reliably. Do not label them as official CAT figural test formats.

## 4. What the structural validator does and does not prove

The corrected validator run reports:
- 800 records across TWK/TIU/TKP/SKB (200 each);
- no missing/duplicate IDs;
- exactly five A–E option lines per question;
- expected answer-key and TKP score structures;
- no structural errors.

It does **not** establish:
- correct or current legal/regulatory references;
- unambiguous answer keys;
- plausible distractors;
- semantic uniqueness;
- appropriate difficulty/discrimination;
- psychometric validity or representative exam coverage.

## 5. Publication gates

- [ ] TWK-49–200: 152 items receive substantive option rewrite and independent key review.
- [ ] SKB-85–200: 116 explanations rewritten item-by-item and technical references checked.
- [ ] TIU-181–200: glyph rendering/accessibility and answer logic checked on supported devices.
- [ ] All 800 items: independent academic/content review and duplicate-semantic review.
- [ ] A second reviewer signs off each revised batch.
- [ ] Re-run structural validator after revisions.
- [ ] Keep the bank marked draft until the above gates pass.

**Editorial rule:** do not auto-rewrite hundreds of questions with a single generic template to silence the warnings. A cosmetic rewrite would hide the warning without improving the assessment. Each item requires scenario-specific distractors, a defensible key, and an explanation that teaches the underlying concept.
