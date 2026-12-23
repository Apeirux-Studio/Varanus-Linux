---
name: commit-msg
description: Write a commit header from the staged changes.
disable-model-invocation: true
model: haiku
---

Staged changes:
!`git diff --staged`

Write a single commit header line:
type(scope): imperative description, max 72 chars

Print only that one line. No body, no explanation.   
**NEVER** add a Co-authored tag unless **explicitly** asked to.