# Language Learning (prototype)

These are hand-built e-ink layout mockups, not photos or screenshots of a running Kindle.

![Selection menu and paired reading view](01-selection-and-pairs.png)

![Contextual vocabulary and reversed learning view](02-vocabulary-and-reverse.png)

### Try it

1. Set **Translation Language** to the language you want to learn (disable “use primary language” for this setting if necessary). For Spanish, select Spanish. Set **Dictionary Language** to your preferred explanation language (German or English, for example).
2. Open a reflowable book, select a few sentences, then choose **Language Learning (KOA)**. The action is in the normal highlight menu; you can remove or reorder it in Menus & Buttons.
3. Read the original and translation as paired sentences. Tap a word on the learning-language line to view its generated contextual gloss, lemma and grammar. Use **Dictionary** for the native dictionary if available. If the model left out a gloss, the dictionary remains available.
4. In a book already written in the learning language, the same action detects the reverse direction. Use **Hide translation / Show translation** to practise without looking at the translation.
5. Close the view to return to the book. This is a separate, temporary reader window, not a document reflow or EPUB rewrite.

The action requests a structured translation and contextual vocabulary from the already configured KOAssistant provider. It does not ask for adjacent passages, a whole chapter, web search or book content tools; standard provider and privacy settings still apply. The model's explanations may be wrong. Word cards do not make a further provider call. The v1 word segmentation is intended for whitespace-separated languages like Spanish; CJK and other scripts requiring segmentation are not fully supported.

### On-device acceptance checklist (not yet run)

- On a Kindle, select the three invented sentences in the mockup in a scratch EPUB.
- Confirm the normal highlight action opens sentence pairs, not raw JSON.
- Tap *tengo*, *frío* and a function word; close each word card and verify the reading position.
- Select the Spanish passage in reverse mode. Toggle translation visibility and verify the original remains selectable.
- Try a longer selection, then a refusal or malformed response. Verify that the reader is not stuck or changed.
- Test against the device's KOReader version and provider; existing translate/dictionary actions still work.
