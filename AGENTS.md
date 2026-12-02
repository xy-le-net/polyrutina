# Instructions for coding agents

## Project
- Polyrutina is a Flutter/Dart app, currently developed and tested for Android and Windows.
- Application code is organized feature-first under `lib/features/<feature>/`.
- `lib/core/` contains cross-feature infrastructure; `lib/shared/` contains reusable UI and helpers.
- Read `README.md` and the relevant code/tests before making architectural assumptions.

## Project documentation
- Before starting a task, read `ARCHITECTURE.md`, `ADR.md`, `GLOSSARY.md`, `TODO.md`, `EXAMPLES.md`, and `UI_FLOWS.md`, in addition to the relevant code and tests.
- For tasks that navigate, modify, add, remove, or move files under `lib/`, consult `LIBRARY_MAP.md` and update it when the source inventory or file responsibilities change.
- Keep documentation consistent with the implementation. Update the relevant architecture, decisions, glossary, examples, or TODO status when a change affects them; do not leave completed work listed as pending or present proposals as implemented facts.
- Update `CHANGELOG.md` under `Unreleased` for notable user-visible features, behavior changes, and fixes. It does not need to be read for every task or updated for routine internal refactors. Do not invent release dates or mark a release without evidence.
- Record durable, project-wide user instructions in this file. Keep one-off requests out; preserve the intended scope and resolve conflicts with higher-priority instructions rather than copying them blindly.
- Keep each Markdown source paired with a Russian copy named `<name>_ru.md` in the same directory, except `README.md`, which already contains both languages. When either copy changes, update the pair so their meaning, structure, examples, and links remain aligned. Do not create `_ru_ru.md`; keep code identifiers and paths unchanged.

## Change guidelines
- Make the smallest change that fully addresses the request. Preserve existing behavior outside its scope.
- Follow nearby naming, formatting, localization, and UI patterns; search for existing helpers before adding new ones.
- Put every code comment on its own line; never append a comment to code. Keep comment lines within 80 columns and wrap prose into short lines or paragraphs.
- Comment intent, invariants, lifecycle, or non-obvious behavior; avoid comments that merely restate the code. Recheck nearby comments when behavior changes.
- Start every maintained source file under `lib/` with a brief header comment stating its purpose and its direct relationships to other modules. Use the language's native comment syntax and keep it within the comment style rules above.
- Do not add headers by hand to generated files. Update their source/generator instead; retain generated-file markers and document the source relationship in the maintained source file.
- Keep domain rules in the owning feature's `domain/` layer. Do not import Flutter there.
- Do not let a feature's `domain/` or `data/` layer depend on another feature. The architecture test enforces these boundaries.
- Keep user-visible text in `assets/i18n.json` and update both Russian and English entries.
- Do not edit generated files such as Drift `*.g.dart` by hand.
- Avoid unrelated edits to build logs, generated files, or user changes.

## Validation
- Run `dart format` on changed Dart files.
- Run `flutter analyze`.
- Run the smallest relevant test first: `flutter test <test-file-or-directory>`.
- Run `flutter test` when the change may affect behavior across features.
- The CI workflow runs `flutter pub get`, `flutter analyze`, and `flutter test`.
- For platform-specific changes, run the relevant build when practical:
  - Android: `flutter build apk --release`
  - Windows: `flutter build windows --release`
- Report commands that were not run and any failures or hangs; do not claim a build passed unless it completed successfully.

## Data and safety
- Journal/import/export changes can affect user data. Preserve existing archive compatibility and add focused tests for format or migration changes.
- Do not delete user data, change signing/configuration, or run destructive cleanup without explicit approval.
- Never add credentials, tokens, or other secrets to the repository.