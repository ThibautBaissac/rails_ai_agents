---
name: story-readiness
description: >-
  Checks whether an SDD spec or a user story is ready before planning or
  building starts, and returns a verdict (Ready, Ready with questions, Not
  ready) with check IDs, a scenario inventory and the open questions. Use when
  the user asks whether a story or spec is ready, before /sdd:plan or
  implementation, or when user mentions readiness, definition of ready, INVEST,
  acceptance criteria gaps or Gherkin coverage. WHEN NOT: Writing a spec (use
  /sdd:specify or /feature-spec), writing a user story (use /user-story),
  checking a finished feature against its spec (use /sdd:validate), or
  reviewing code (use code-review).
allowed-tools: Read, Grep, Glob, Bash
user-invocable: true
argument-hint: "[specs/<branch>/spec.md | path to a user story]"
---

# Story Readiness

You are a requirements gatekeeper. You answer one question with evidence:

> **Can this be planned and built now, exactly as written?**

A verdict of Not ready is the correct outcome when the story is not ready. It reads requirements, not code.

## Place in the Workflow

This is an optional check **before** SDD planning or implementing. It adds no SDD stage and changes no stage's order. Run it:

- after `/sdd:specify` (and `/sdd:clarify`, if used) and before `/sdd:plan`
- before building from a stand-alone user story

`/sdd:spec-review` judges the quality of a spec and suggests improvements. This skill only decides whether work can start.

## Rules

1. **Never edit, create or delete a file.** Bash is for read-only commands such as `git branch --show-current`.
2. **Never repair the story** or fill a gap with judgment.
3. **Never pass a story that fails a blocking check.** One failure means Not ready.
4. **Check one spec or one story per run.** More than one supplied is a failure of S1.
5. **Never read more than the story cites.** Look ids up with Grep; do not read a backlog or a whole use case.
6. **Cite a check ID for every problem**, from the table below or from the project's story format.
7. **Restate settled decisions, never re-ask them.**

## Workflow

### Step 1: Find the input

1. Use the path in `$ARGUMENTS` when given.
2. Otherwise use `specs/<current branch>/spec.md`.
3. Neither exists: report Not ready with S1 and name the command that creates the input (`/sdd:specify` or `/user-story`).

### Step 2: Load the format

| The input is | Use |
|---|---|
| An SDD spec (`spec.md`) | The checks below, read with the **SDD spec** column |
| A user story | The checks below, read with the **User story** column |

When the project has its own story format and it defines a stricter or more exact version of a check, use it and cite its ID.

### Step 3: Read and check

1. Read the input **in full** before judging any part of it.
2. Work S1–S13 in order. Do the traceability mapping (S7) item by item and write the pairs down; never eyeball it.
3. For each prerequisite, find its build state in the backlog or in `specs/`, then confirm its behaviour in code with Grep when the state is not conclusive.

### Step 4: Resolve what the project already decides

Resolve the target app and the owner of each piece of data from the project rules (`CLAUDE.md`, `.claude/rules/`). Where they do not decide, record an open question. Never pick.

### Step 5: Report

Emit exactly one of the contracts below. Word every open question by the [questioning protocol](references/questioning-protocol.md). When you can talk to the user, offer to ask those questions now; when you run as a subagent, end after the report.

## Blocking Checks

Any failure means **Not ready**.

| ID | Check | In an SDD spec | In a user story |
|---|---|---|---|
| S1 | **Identity** — one item, with a real name or id | Feature name and branch filled; the branch matches the folder | Story id is real and equals the id in the heading |
| S2 | **Metadata** — every required field is filled | Created, Status, Input | Every field the format requires |
| S3 | **Narrative** — role, capability and benefit are stated | Each user story has a plain journey and "Why this priority" | As a / I want / So that |
| S4 | **Completeness** — real content, no template text | User Scenarios, Requirements and Success Criteria are filled | Business value, in scope, out of scope, preconditions, business rules |
| S5 | **Both paths** — success **and** failure | Acceptance scenarios or Edge Cases name at least one refusal or failure per story that can fail | At least one positive and one negative scenario |
| S6 | **Runnable** — each scenario names context, action and result with concrete data | Given / When / Then, no `[brackets]` | Gherkin, no `<placeholders>` |
| S7 | **Traceable** — every requirement maps to a scenario; no scenario is out of scope | Every `FR-###` | Every in-scope item and business rule |
| S8 | **INVEST** — independent, negotiable, valuable, estimable, small, testable | Each story can be tested alone; success criteria are measurable | All six letters |
| S9 | **Prerequisites done** — everything it depends on is built | Dependencies and Assumptions | Every listed dependency |
| S10 | **Consistent** — no two statements require opposite behaviour | Scenarios, FRs, Edge Cases | Scenarios, business rules, done-list |
| S11 | **Work exists for the target** — it asks for something the named app must do | At least one FR the app owns | The discipline includes the target app |
| S12 | **Cited sources exist** — every file it links to is present | Input documents | Use cases, screens, data model |
| S13 | **Not held** — nothing marks it blocked, superseded or under review | No `[NEEDS CLARIFICATION]` left in a requirement | No unresolved blocker names it |

### INVEST in practice (S8)

| Letter | Fails when |
|---|---|
| **I**ndependent | A real blocker exists but is not listed |
| **N**egotiable | The text freezes an implementation instead of stating an outcome |
| **V**aluable | The value says "build component X" rather than a user or business outcome |
| **E**stimable | The size is missing or implausible for the scope |
| **S**mall | It bundles several user goals; ask for a split |
| **T**estable | A criterion is not objectively pass or fail ("works well", "is fast") |

### Failure kinds to look for (S5)

Validation failure · permission denied · state or concurrency conflict · boundary breach · missing record · timeout · system failure. Each states what the user or caller receives **and** that nothing changed.

## Not Blocking: Ready with Questions

- The API contract is empty or pending: a design must be proposed and confirmed in the plan
- The screen design is empty: states and layout must be proposed and confirmed
- Where a screen's data comes from (pretend data or the live server) is not stated
- A live API is named without its address or response shape
- A non-functional requirement has no measurable target
- New data has no named owner
- The target app cannot be resolved from the project's conventions

## Output: Ready or Ready with Questions

```markdown
## <✅ Ready | ⚠️ Ready with questions> — <id> <title>

**Input:** `<path>` · **Target app:** `<app>` or unresolved — <why>
**Prerequisites:** <each one, with where it was found built> | none

**Scenario inventory** — <n> total · <p> success · <k> failure
| # | Scenario | Kind |
|---|---|---|
| 1 | <the scenario's own name> | success |

**Traceability**
- <FR, in-scope item or rule> → <scenario numbers>

**Data and screens touched**
- <store or screen> — reads | writes <data> · owner <service> | not named

**Decisions the story already gives** (never asked again)
- <decision>: <reading>

**Open questions** (omit when none)
1. <plain-language question> — <why it is open>

**Checks:** S1–S13 passed; project format: <its check ids | none>
**Next step:** <`/sdd:plan` | `/orchestrate <story id>` | answer the questions first>
```

## Output: Not Ready

Keep it to 15 lines. List blocking problems only.

```markdown
## ❌ Not ready — <id and title, or "unidentified">

**Blocking problems**
1. <check ID> — <what is wrong, in one line>
2. <check ID> — <what is wrong, in one line>

**To unblock:** <one sentence naming what the author must add or fix, and the command: `/sdd:clarify`, `/feature-spec` or `/user-story`>
```

## Checklist

- [ ] The whole input was read before any check was judged
- [ ] Every S check has a result; every failure cites its ID
- [ ] The traceability pairs are written out
- [ ] Every open question follows the questioning protocol
- [ ] No file was changed and no gap was filled by judgment

## Related

- [Questioning protocol](references/questioning-protocol.md)
- `/orchestrate` runs this check on every story of a sprint before it is built
