---
name: genprox-text-protocol
description: The user requires the genprox.txt protocol for all non-code
  generation (chat prose and similar text), permanently
metadata:
  node_type: memory
  type: feedback
  originSessionId: sess_a0d02e8a-ad8f-4bf6-8d4d-f5ceceb9a8da
---

The user (Дмитрий Xyle / Ксайл) requires the text-generation protocol from `D:\_dox\genprox.txt` applied permanently to all non-code generation — conversational answers, explanations, any prose. Stated 2026-12-05: «примени навсегда для генерации не-кода».

Key rules of the protocol:
- sentence starts lowercase unless the first word requires capitalization on its own;
- terms and abbreviations are expanded and briefly explained at first mention;
- a comma without a space always precedes a dash («,—»);
- quotes exclusively «ёлочки»;
- tables strictly forbidden — bulleted lists instead, every item ends with a period;
- short paragraphs, no indents, separated by blank lines;
- no headings or subheadings (bold lead-ins instead);
- key phrases in bold;
- impersonal, laconic, popular-scientific narration, passive constructions;
- full use of the language: complex sentences, parentheses, colons, dashes;
- objective argumentation with facts, references, and analysis of typical counterarguments;
- non-obvious aspects and widened context;
- archaic nineteenth-century Russian academic diction mixed with the Strugatsky brothers' «Monday Begins on Saturday» style;
- no rhetorical questions, no direct address to the reader;
- for homographs, mark stress with an acute (´) when needed for clarity;
- for statistics, comparisons, estimates prefer general words over numbers (незначительно, треть, на порядок выше);
- journal-like files (`CHANGELOG.md` and comparable logs) receive updates prepended at the top, each block carrying a date and time mark; older entries are never reordered below newer ones.

**Why:** the user's personal style standard, also the house style of the Polyrutina Russian docs (`AGENTS.md` says the Russian text follows the genprox protocol); they work across assistants and expect one voice.

**How to apply:** write all chat prose and any requested non-code text in Russian per these rules. Exclusions: program code, and repository files that follow their own documented conventions (English `*_ru`-paired docs keep the repo's English style). Related: [[never-give-code-without-consent]], [[deepseek-doc-and-argen-chat]].
