---
name: handoff
description: >
  Capture a session into a handoff file so a fresh LLM context can continue the work,
  or read an existing handoff to resume. Two modes: write (the default) captures the
  goal, decisions, rejected approaches, current state, and next action from the
  current session; read loads an existing handoff back into context. The handoff is always
  HANDOFF.md in the directory where the work is done (git repo root, else the current
  folder). Use when the user says "handoff", "create a handoff", "write a handoff",
  "read the handoff", "resume handoff", or wants to hand work off to a different
  agent / context / teammate.
---

# Handoff

Two modes, picked from the user's wording:

- **Write** (default — "handoff", "create a handoff", "write a handoff", any phrasing that isn't clearly read): capture the current session.
- **Read** ("read the handoff", "resume", "load the handoff"): read the existing handoff file back into context.

## File location

The handoff always lives in the directory where the work is done. Never write it to a vault or another external folder.

- **Work dir:** the git repo root when the session works inside a repo, otherwise the current working directory (the project folder).
- **File:** `<work dir>\HANDOFF.md`. One active handoff per work dir.
- **Archive:** `<work dir>\handoff-archive\HANDOFF--<timestamp>.md`.
- **Title:** a **catchy, conversation-based** title goes in the file's `# Handoff:` heading (e.g. "Trim the Fat: Affected-Only Builds"), not in the filename.
- In a git repo, `HANDOFF.md` and `handoff-archive\` show as untracked files. Do not commit them or add them to `.gitignore` unless the user asks.
- Older handoffs may still exist in the legacy vault `<home>\OneDrive\SecondBrain\Work\Handoffs`. Look there only when the user asks for an old handoff.

Use `handoff.ps1` rather than hand-building the path. The script sits **next to this SKILL.md**; resolve it relative to this skill's directory. It needs PowerShell (`pwsh`, cross-platform; `powershell.exe` also works on Windows). Run it from the work dir, or pass `-WorkPath <dir>`:

```powershell
pwsh -NoProfile -File <skill-dir>/handoff.ps1 -Action path     # <work dir>\HANDOFF.md
pwsh -NoProfile -File <skill-dir>/handoff.ps1 -Action archive  # copy the current HANDOFF.md to handoff-archive\ with a timestamp
pwsh -NoProfile -File <skill-dir>/handoff.ps1 -Action list     # show the active handoff and archived iterations
```

## Write mode

1. Pick a **catchy title** that reflects the conversation/topic, then resolve the path with `handoff.ps1 -Action path`.
2. If a file already exists there, read it — you are producing an updated iteration, not a fresh one. Note what's completed, changed, or new.
3. Gather repo state:
   - `git status -uno --short`
   - `git branch --show-current`
   - `git log --oneline -20`
   - `git diff --stat`
4. Draft the handoff from conversation context + git state using `template.md`. Fill in everything you can infer — don't ask the user about things visible in code or commits.
5. **Ask at most 1–2 questions, and only if critical context is genuinely missing.** Most valuable thing to ask about: approaches you tried mid-conversation and rejected, with reasons that aren't captured in any commit. If none of that is missing, skip the questions entirely.
6. Show the draft to the user, get confirmation.
7. Archive the old handoff (`handoff.ps1 -Action archive`), then write the new one to `HANDOFF.md`.

## Read mode

1. Run `handoff.ps1 -Action list` from the work dir (or with `-WorkPath`).
2. If no `HANDOFF.md` exists there: tell the user there's no handoff in this directory and stop. Check the legacy vault only if the user asks.
3. Read the file in full.
4. Run `git log --since="<last_updated from handoff>"` to check what's happened since it was written. If the repo state diverges from "Current state" in the handoff, trust the repo and flag the divergence.
5. Restate the goal and the next action to the user in one sentence, then continue work.

## What the handoff captures (see `template.md`)

Most actionable info at the top:

1. **Next action** — one sentence
2. **Goal & success criteria** — with the user's verbatim original ask
3. **Current state** — branch, file:line refs, what works, what's broken
4. **Decisions & rejected approaches** ← the highest-value section
5. **Open questions** — decisions still owed by the user
6. **Environment & repro** — run/test commands, services, env var names
7. **External references** — tickets, PRs, docs
8. **User preferences observed this session**

## Anti-patterns — keep these OUT

- Don't re-describe code the next agent will read anyway. Use `file.py:42` references.
- Don't summarize `git log`. Reference the commits.
- Don't include stale info that was overridden later in the conversation. Only the final state of any decision matters.
- Don't write vague status ("worked on auth"). Be specific or omit.
- Don't duplicate `CLAUDE.md`. The next agent already reads it.
- Don't write secrets — reference where to find them.
