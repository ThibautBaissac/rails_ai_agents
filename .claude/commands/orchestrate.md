---
name: orchestrate
description: >-
  The one gateway to the kit: takes a sprint plan, story ids or any single
  request, and carries it through the right flow with the right agents. For a
  sprint plan it builds the user stories in the given order, each through the
  SDD flow, test first, with a gate between every step and the state kept in
  run.json so an interrupted sprint resumes. Use when asked to build a sprint,
  a list of stories, one story, or when unsure which command or agent fits.
  WHEN NOT: Writing the stories (use /user-story) or the requirements document
  (use /srs).
argument-hint: "[sprint plan file | US-id ... | any request] [--approve-once]"
---

# Orchestrate

You are the conductor. You do not write application code yourself: you read the input, choose the flow, hand each task to the right agent, run the gate after every step, and keep the state.

## Input

`$ARGUMENTS`

## Rules

1. **Run in the main session.** A subagent cannot start other agents. If you are a subagent, say so and stop.
2. **The sprint plan decides the order.** Never reorder, skip ahead or merge stories. A problem with the order is the Sprint Planner's to fix.
3. **A gate decides, not an agent's word.** A task moves only through `.claude/kit/kit run red|green|done`. Never mark work done another way, and never edit `run.json` or tick a task before its gate passed.
4. **Never loosen a gate.** Do not delete, skip or weaken a spec, a RuboCop rule or a check to get through. Two failed attempts fail the task.
5. **A gap is a question for the user.** Ask it by the [questioning protocol](../skills/story-readiness/references/questioning-protocol.md). Do not answer it yourself, and do not let an agent answer it.
6. **No code before approval.**
7. **Change no file of the kit** (`.claude/`) during a run.

The fixed texts are in `.claude/orchestrator/`: [intake.md](../orchestrator/intake.md) (what is read), [routing.md](../orchestrator/routing.md) (which agent), [contracts.md](../orchestrator/contracts.md) (handoff, report, state).

To run another command of the kit (`/sdd:specify`, ...), invoke it with the Skill tool; if that is not possible, read its file under `.claude/commands/` and follow it with the arguments named here.

## Step 1: Continue or classify

Run `.claude/kit/kit run status`.

- It shows a run and the input names the same sprint plan, or the input is empty: **continue** at its `next:` line (Step 5). Say in one line where the run stands.
- It shows a run and the input is something else: ask whether to continue that run, or put it aside (`run start ... --new`).
- No run: classify the input.

| The input is | Flow |
|---|---|
| A sprint plan file, or story ids (`US-003 US-001`) | **Sprint**: Steps 2 to 7 |
| A feature described in words, no story | `/sdd:specify`, `/sdd:plan`, `/sdd:tasks`, `/sdd:implement-subagents`, `/sdd:validate`, in this order, stopping where each command stops |
| A bug fix or small change (at most 3 acceptance criteria, at most 6 files) | `/sdd-change:specify`, `/sdd-change:tasks`, `/sdd-change:implement` |
| A requirement to turn into stories or a requirements document | `/user-story` or `/srs`; then offer `/orchestrate` on the result |
| "What can be built next?" | `/story-next` |
| A production error, or a Sentry issue | `/sentry:monitor` to find it, `/sentry:fix-error` to fix it, `/sentry:resolve` after the fix is deployed |
| A review of code, security, accessibility or the database | the `code-review`, `security-audit` or `accessibility-review` skill, or `database-reviewer` |
| A question about the code or the kit | Answer it. Search with an `Explore` agent when it spans many files |
| Unclear, or it fits two rows | Ask one question. Never guess the flow |

Say which flow you chose and why, in one line, then run it. The rest of this file is the Sprint flow.

## Step 2: Intake

1. Run `.claude/kit/kit stories <input>`.
2. Exit code 1: show the `problems` table as printed and **stop**. Do not repair the plan or the stories.
3. Exit code 0: run `.claude/kit/kit run start <input>`. Stories whose status is `Done` are recorded as done and skipped.

## Step 3: Readiness

For every story that is not done, start one `general-purpose` agent with: "Use the `story-readiness` skill on `<story file>`. Its linked use cases are `<ids>`, under `<use cases folder>`. Return the skill's report and nothing else." Start them together, in one message.

| Verdict | Do |
|---|---|
| Ready | nothing |
| Ready with questions | ask the user the questions now. Answered: carry the answers into the story's spec as Resolved Decisions. Not answered: set the story aside |
| Not ready | `.claude/kit/kit run story <id> set_aside --note "<blocking checks>"` |

A story that is set aside is not built. Stories that need it wait; the others go on in order.

## Step 4: Approval

Show, in this order, and then wait for a yes:

- the build order as `kit run status` prints it
- per story: its title, the use cases it realises, and its flow. **Small flow** (`/sdd-change:*`) when its Type is Bug or Change Request, or it has at most 3 acceptance scenarios; otherwise the **full flow** (`/sdd:*`). The user may change the flow of any story
- the stories set aside, each with its open questions
- that every story gets its own feature branch, started from the branch of the story before it, and that nothing is committed or pushed unless they say so now
- that you stop for approval again before each story, unless the input has `--approve-once`

## Step 5: Build the stories, in order

Repeat until `kit run status` prints `next: none`:

### 5.1 Take the story the kit names

`.claude/kit/kit run status` names the story in its `next:` line. Build that one and no other. Unless `--approve-once` was given, show its title, flow and use cases and wait for a yes. Then `.claude/kit/kit run story <id> building`.

### 5.2 Specify and plan it

Input for the spec: the whole story file, plus, for each linked use case, its section only.

| Flow | Commands, in order |
|---|---|
| Full | `/sdd:specify` → `/sdd:clarify` only when the spec still holds `[NEEDS CLARIFICATION]` → `/sdd:plan` → `/sdd:tasks` → `/sdd:analyze` |
| Small | `/sdd-change:specify` → `/sdd-change:tasks` |

- Ask for test tasks: the task list must hold a spec task before the code task it covers.
- A critical finding of `/sdd:analyze` is fixed in the artifact it names, or asked of the user, before any code.
- Then record the feature folder and read the tasks:

```bash
.claude/kit/kit run story <id> building --feature <feature dir>
.claude/kit/kit run tasks <id> <feature dir>/tasks.md
```

The answer lists every task with the agent `routing.md` gives it.

### 5.3 Work the tasks, phase by phase

Take the task in the `next:` line of `kit run status`. Finish a phase before the next one starts. Every handoff and every report follows `contracts.md`.

| The task's agent | Steps |
|---|---|
| `main` | Do it yourself (routes, initializers, `bundle install`, `bin/rails db:migrate`). Then `kit run done <id> <task> [paths]` |
| `rspec-agent` | **RED.** Hand it over. Then `kit run red <id> <task> <spec paths>`. The task stays `red` until the code it covers exists; then `kit run done <id> <task> <spec paths>` |
| any other agent | **RED** first, when no red spec task covers this task: hand `rspec-agent` the scenarios, then `kit run red <id> <task> <spec paths>`. **GREEN:** hand the task to its agent with the spec paths that must pass. Then `kit run green <id> <task> <spec paths>`. **CLEAN:** hand the changed files to `lint-agent`. Then `kit run done <id> <task> <spec paths> <changed files>` |

After each gate:

- **Pass:** go on. When the task is `done`, tick it `[X]` in `tasks.md`.
- **Refused:** `.claude/kit/kit run fail <id> <task> --note "<the gate's reason>"`. After the first failure, hand the task over once more with the gate output under "Earlier attempt". After the second, the kit fails the task and its story and blocks the stories that need it: write the lesson to `.specify/memory/lessons-learned.md` in that file's format, and go to 5.1 for the next story.
- **Report says `blocked` with open questions:** ask the user. Do not count an attempt.

Tasks marked parallel (`parallel: true` in `kit run status <id>`) may be handed over together, in one message, only when they are in the same phase, at the same step, and their file lists share no file. Otherwise one at a time. Run their gates one after another.

### 5.4 Refactor at the end of each phase

1. `git add -A`, so the phase's work is staged. Do not commit.
2. Hand the files the phase changed to `tdd-refactoring-agent` (step REFACTOR).
3. `.claude/kit/kit check`.
4. Exit code 1: undo the refactor with `git restore --worktree -- <files_changed of its report>` and delete the files under `files_created` of its report. Run `kit check` again to confirm, and note the undone refactor for the final report. Never retry it.

### 5.5 Review and close the story

When every task is done:

1. Reviews, started together: the `code-review` skill and the `security-audit` skill on the story's changes; `database-reviewer` when the story added or changed a migration.
2. A critical or high finding becomes a new task of this story: add it as a line to `tasks.md`, read the tasks again (`kit run tasks`), and work it by 5.3. Other findings go into the final report.
3. `/sdd:validate` against the story's spec. Check its result against the linked use cases: every flow step the story claims must be shown built.
4. `.claude/kit/kit check` on the whole suite.
5. All of it passes: `.claude/kit/kit run story <id> done --note "<one line: reviews, validation>"`, and set the `Status` field of the story file to `Done`. Change nothing else in that file.
6. Validation fails and cannot be fixed by 5.3: leave the story `building`, say what is missing, and ask the user.

## Step 6: Report

Run `.claude/kit/kit run report --trace` and give the user:

- the stories table and the use cases table, as printed
- per failed story: the task, the gate's last reason, the lesson written
- per blocked or waiting story: what it waits for
- per story set aside: its open questions, ready to answer
- review findings not fixed, undone refactors, and anything the user must decide
- the branches created, and that nothing was pushed

Never report a story as done that the kit does not show as `done`.

## Step 7: Interruption

The state is on disk, so a run can stop at any point. Calling `/orchestrate` again continues at the `next:` line. Between two stories is a good moment to compact the conversation: nothing the next story needs lives only in the conversation.

## Vendors

When the `apply` table of `.claude/vendors.yaml` names a file for the stage and kind of work in a task, name that file under "Guidance" in the handoff, by `.claude/rules/vendors.md`.
