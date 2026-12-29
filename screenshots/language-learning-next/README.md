# Language Learning: three optional refinements

**Design draft only, stacked on the existing Language Learning PR.** Nothing in the plugin runtime changes in this branch. The images are actual captures of the self-contained HTML interaction prototype, not Kindle screenshots. The prototype uses an invented Spanish passage and an in-memory sample glossary and review queue. It sends nothing anywhere.

Open [prototype.html](prototype.html) locally in a browser (download it from GitHub first). Tap or drag within the simulated e-ink screen; the outside controls are only for previewing alternate states. Keep the 18-size reading text from the first PR and retain normal KOReader buttons.

## 1. Progressive hints

![Progressive hints: hidden, cue, full reveal](01-progressive-hints.png)

The reverse reading view offers a single small secondary action for each sentence:
- **Hint** gives a short, deliberately non-translating cue.
- **Show translation** reveals just that sentence. **Hide translation** resets it.
- The existing footer toggle becomes Show all / Practice; no additional toolbar.
- Keep the ordinary source + target view as the forward default; practice is optional in either direction.

Native implementation: reuse the current sentence-pair structure, add an optional hint field to each pair, and track reveal state by sentence index. The existing model can prepare hints in the same initial request. Missing hints should fall back to direct translation, never guessed content. Keep a stable passage anchor when refreshing; verify multi-page selection with KOReader's actual ScrollHtmlWidget ratio APIs (getCurrentRatio / scrollToRatio), not a guessed getter.

## 2. Phrase lookup

![Select an expression and open a contextual gloss](02-phrase-lookup.png)

Tap a single word as before. Long-press and drag across adjacent words to select a phrase in the learning-language line. Open the *same* contextual card for `tengo frío`, not a new reader menu. The card explains the expression and grammar and keeps the containing sentence visible. In the browser prototype, drag across words or Shift-click two endpoints.

Native implementation: preserve the normal single-tap links; use the existing selection/hold path for a multiword range, constrained to one sentence. Ask the configured AI provider only when a requested phrase was not pre-generated or cached, using the selected expression and its sentence, not the book. Never force a new round-trip for a word that already has a contextual card. Native Dictionary continues to respect KOReader/KOAssistant lookup configuration (including AI bypass if enabled). Explicitly test the gesture on actual e-ink hardware; browser drag is not proof of native touch behavior.

## 3. Standalone vocabulary review (inside KOAssistant)

![Quick Actions entry and one-card review](03-standalone-review.png)

The only new persistent control is **Review vocabulary** in the existing customizable Quick Actions panel, with a small due count. It is not a separate app or dashboard. The existing contextual word/phrase card gets a single **Remember** toggle alongside Dictionary and Close. No additional reader buttons, no Anki, no export.

Review is self-paced, one item per screen:
1. Show the Spanish expression in the sentence where it was encountered.
2. Reveal its contextual meaning/grammar. The prompt stays in the same position.
3. **Again** puts it at the back of the current session; **Got it** completes it for now.
4. Done returns to Quick Actions; closing review does not change the open book.

Native implementation: opt-in local queue grouped by learning language. Save keyed word/phrase, optional lemma, selected sentence, contextual gloss and next-due date; deduplicate exact repeat lookups, allow removing an entry from the same card. Start with a simple adaptive interval schedule, capped daily session, and no background API calls. Keep review data in KOAssistant's own settings/storage (with explicit removal), separate from the user's book files. No third-party service. The browser demo only tracks a session; persistence, scheduling and integration are intentionally not implemented here.

## Decision / acceptance

- Does the hint line feel intuitive without increasing visual noise?
- Is long-press/drag a better phrase gesture than adding a permanent button?
- Is Remember + one Quick Actions entry enough for review?
- Once selected, implement one slice at a time in the actual plugin. Test real Kindle touch, multi-page view position, slow/e-ink refresh, provider privacy, and regressions for existing translation/dictionary actions.

## Reproduce the prototype captures

From this directory, install Python Playwright and Pillow, and install its Chromium with `python -m playwright install chromium`. Run `python capture_prototype.py` (or set `KOA_CHROMIUM_BINARY` to an installed Chromium binary). The script checks desktop and mobile interactions with the example passage and recreates the three PNG previews.

23 browser assertions passed: per-sentence hint/reveal, phrase drag and keyboard range, ordinary word lookup, remember and review flow, requeue vs completion, reverse and forward reading, mobile tap and horizontal sizing, and no JavaScript errors. No native Lua runtime or Kindle test is claimed.
