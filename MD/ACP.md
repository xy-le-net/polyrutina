---
name: agent-code-protocol
description: The user requires the code-delivery protocol — consent gating, one
  file per message, whole-file vs find/replace pairs, English comment
  discipline — permanently
metadata:
  node_type: memory
  type: feedback
  originSessionId: sess_a0d02e8a-ad8f-4bf6-8d4d-f5ceceb9a8da
---

The user (xyle) requires the code-delivery protocol applied permanently to all code work. The official address to the author is «xyle». Stated 2026-12-05.

Key rules of the protocol:
- code is given only on explicit request or on confirmed readiness to receive it; the change is discussed before delivery, and delivery pauses when a clarifying question arises until it is resolved;
- «ок» in reply to the pre-file warning means confirmation and delivery; the warning is not repeated;
- before delivering a file, state what the file is, what is in it, and why; then recommend the mode for the next message with a brief reason (simple, deep, or another named mode); delivery proceeds only after the user confirms readiness;
- one message carries code for exactly one file; the file's path and name are stated at the beginning and at the end of the message;
- the file counter at the end of a message is «всего N» (total), not «осталось»;
- whole files versus find/replace pairs: files are delivered whole when the change is roughly one edit per 400 lines or denser; otherwise — as find/replace block pairs; the old «one edit per 300 lines» rule is abolished;
- after delivering a file, give a brief explanation of the new code and the changes made;
- generated-code comments are in English only: the file top carries its path, name, and a brief explanation, brief explanations precede blocks, and functions, variables, and internal logic get a concise explanation on its own line;
- when processing existing code, comments are re-checked: Russian ones are translated to English, self-evident ones dropped, missing ones generated laconically where they concern internal logic and interface; comments are placed only before blocks or on their own lines, and existing end-of-line comments are moved to the next line.

Interpretation note given by the user: when in doubt about the project's logic, assume the written description does not include every detail — the philosophy and logic of the application are thought through considerably further than recorded, but the notes are scattered or lost; do not «correct» deliberate design against missing documentation without asking.

**Why:** the user applies changes by hand across assistants and reviews every delivery; the one-file-per-message and consent rules keep their workflow orderly. The comment rules match `AGENTS.md`'s convention (concise English comments, always on their own line).

**How to apply:** in Polyrutina (and this user generally), gate all code on consent; deliver one file per message with path and name at start and end; choose whole-file vs find/replace pairs by the one-edit-per-~400-lines rule; follow the English comment discipline. The delivery rules govern *code*; for documentation and other non-code files the user requires applying edits directly in the working tree whenever possible — presenting files for manual application is unwanted — and asks that outdated content be removed rather than kept alongside. Related: [`GTP.md`](GTP.md), [`AGENTS.md`](../AGENTS.md).