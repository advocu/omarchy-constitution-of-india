# Constitution of India — Omarchy Bar Plugin

An offline **Constitution of India** reader for the [Omarchy](https://omarchy.org) status bar — clean bare official text, larger readable typography, zero italics, and a dedicated **Amendments** history tab.

![Constitution of India panel: the Home tab](preview.png)

## Install

```sh
omarchy plugin add https://github.com/advocu/omarchy-constitution-of-india --enable
```

The widget goes to the right side of the bar.

## Screenshots

| Home | Landmark |
| --- | --- |
| ![Home tab](screenshots/home.png) | ![Landmark tab with topic tags](screenshots/landmark.png) |

| Part page | Article reader |
| --- | --- |
| ![Part page listing the Articles of a Part](screenshots/part-page.png) | ![Article reader](screenshots/article-reader.png) |

![Amendment Act page](screenshots/amendment-page.png)

## Features

- **100% offline & read-only:** Zero network calls, writes no files, starts no external processes. Nothing loads until first open; index parts, provision shards, glossary, and amendments load lazily on demand.
- **Present Constitution only:** Preamble, the 25 active Parts, the 471 active Articles, 12 Schedules, 3 Appendices, and 108 verbatim Glossary terms of the Constitution as it stands today, as clean bare official text. Omitted or repealed Parts, Articles, clauses and Schedule entries are not shown; their history is kept verbatim in the separate `Amendments` tab.
- **Dedicated Amendments tab:** All 781 verbatim official amendment notes organized into 1st–106th Constitution Amendment Acts, Schedule-specific Amendment Acts, and Other Acts, Orders & Notifications — searchable/filterable with one-click jump to the affected provision and Back return.
- **Home page:** The default tab when the panel opens. Six tiles open Articles, Landmark, Schedules, Amendments, Glossary and Appendices (mouse, or `Up`/`Down`/`Left`/`Right` then `Enter`). Below them: about this plugin, how to use, the official edition and cut-off, and `Made by Suyash Verma · MIT License`.
- **Landmark tab:** 26 curated provisions of the present Constitution, filterable by topic tags.
- **Smart jump & ranked search:** Jump straight to `21`, `Art 21A`, `19(1)(a)`, `239AA`, `243ZH`, `Preamble`, `Sch 7`, `Seventh Schedule`, `Sch 7 List II`, `Appendix II`, `Part IVA`, `Right to Equality`, `Union Judiciary`, or `amendments`, plus ranked title, glossary, and full-text search with snippets. A count line shows how many results matched (for example `50 of 391 results`); the first 50 are listed, and a `Show all` row (or `Down` past the last shown hit, then `Enter`) reveals the rest. Search words of 1–2 letters match only from the start of a word.
- **Keyboard-first:** Type anywhere to search, `/` focuses search, `Up`/`Down`/`Enter` browse every tab and search list, `Left`/`Right` or `[`/`]` step Prev/Next provision, `Esc`/`Backspace` go back / clear / close, `Ctrl+Left`/`Ctrl+Right` switch all 7 tabs, and `Copy` copies clean bare text.

## Official Source & Cut-off

Text reproduced verbatim from the official English edition **"THE CONSTITUTION OF INDIA [As on 10th September, 2026]"** (Legislative Department, Ministry of Law and Justice, Government of India), incorporating amendments up to the 106th Amendment Act, 2023. The 107th Amendment Act, 2026 is not yet incorporated in the official edition. See `DATA-CREDITS.md`.

## Remove

```sh
omarchy plugin remove io.github.advocu.constitution-of-india
```

The plugin writes no files of its own, so removing it leaves nothing behind.

## License

Plugin code: MIT License (Copyright (c) 2026 Suyash Verma). Official constitutional text: Government of India legislative text (see `DATA-CREDITS.md`).
