---
name: agent-code-protocol
description: The user's code-delivery protocol — consent gating, one file per
  message, whole-file vs find/replace pairs, English comment discipline
metadata:
  node_type: memory
  type: feedback
  originSessionId: sess_a0d02e8a-ad8f-4bf6-8d4d-f5ceceb9a8da
---

The user's standing protocol for code work (stated 2026-12-05, applies permanently):

- code is given only on explicit request or on confirmed readiness to receive it;
- one message carries code for exactly one file; the file's path and name are stated at the beginning and at the end of the message;
- when working through a series of files, the end of the message states the count of processed and remaining files;
- small files, and files requiring more than three scattered edits, are delivered whole; otherwise — as find/replace block pairs;
- before delivering a file, state its path and name; after delivering, give a brief explanation of the new code and the changes made.

Generated-code comment discipline (English comments only):
- at the top of the file: path, name, and a brief explanation;
- brief explanations before blocks;
- functions, variables, and internal logic get a concise explanation on its own line.

When processing existing code, re-check comments: translate Russian ones to English; drop self-evident ones; generate missing ones laconically where they concern internal logic and interface. Comments are placed only before blocks or on their own lines; existing end-of-line comments are moved to the next line.

Interpretation note given by the user: when in doubt about the project's logic, assume the written description does not include every detail — the philosophy and logic of the application are thought through considerably further than recorded, but the notes are scattered or lost; do not "correct" deliberate design against missing documentation without asking.

**Why:** the user applies changes by hand across assistants and reviews every delivery; the one-file-per-message and consent rules keep their workflow orderly. The comment rules match `AGENTS.md`'s convention (concise English comments, always on their own line).

**How to apply:** in Polyrutina (and this user generally), gate all code on consent; deliver one file per message with path/name at start and end; choose whole-file vs find/replace pairs by the three-edit rule; follow the English comment discipline. Scope update (2026-12-06): the delivery rules govern *code*; for documentation and other non-code files the user requires applying edits directly in the working tree whenever possible — presenting files for manual application is unwanted — and asks that outdated content be removed rather than kept alongside. Extends [[never-give-code-without-consent]]; see also [[genprox-text-protocol]].
