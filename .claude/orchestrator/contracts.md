# Contracts: handoff, report and run state

Fixed forms, so that every agent gets the same kind of input and the gateway gets the same kind of answer.

## Handoff: gateway to agent

The agent starts with an empty context. It knows only this text. Leave a section out when it has nothing to say; never pad it.

```markdown
You are doing one step of one task in a Rails application. Do this step only.

## Task
US-003 T004 — Add archive scope to app/models/order.rb
Step: RED | GREEN | CLEAN | REFACTOR

## Story
<the story's "As a / I want / So that" and only the scenarios and business rules this task covers>

## Use case
<id, title and the flow steps this task touches; nothing else of the use case>

## Plan
<Technical Context and Project Structure of plan.md; the entities of data-model.md this task uses>

## Files
May change: <the task's files>
Must not change: <RED: application code. GREEN: spec files. CLEAN and REFACTOR: behaviour>

## Specs
<RED: the spec file to write; it must fail for the missing behaviour, not for a typo>
<GREEN: the spec paths that must pass>

## Already built
<files created or changed by earlier tasks of this story>

## Guidance
<lessons from .specify/memory/lessons-learned.md tagged [phase:implement] or [phase:all]>
<the vendor file to read for this stage, when the apply table of .claude/vendors.yaml names one>

## Earlier attempt
<second attempt only: the gate output of the first attempt, as printed>

## Answer
End with the report below and nothing after it.
```

Steps and who gets them:

| Step | Agent | Gate the gateway runs afterwards |
|---|---|---|
| RED | `rspec-agent` | `kit run red`: the spec must fail |
| GREEN | the agent from `routing.md` | `kit run green`: the specs must pass |
| CLEAN | `lint-agent` | `kit run done`: specs and RuboCop must pass, and Rails best practices when the application has `config/rails_best_practices.yml` |
| REFACTOR | `tdd-refactoring-agent`, once per phase | `kit check`: if it fails, the refactor is undone |

## Report: agent to gateway

```text
status: done | blocked | failed
files_changed: app/models/order.rb
files_created: none
specs: spec/models/order_spec.rb
commands_run: bin/rails db:migrate
open_questions: none
notes: <at most three lines; what the gateway must know and cannot see in the diff>
```

- `status` is the agent's view. It never moves a task: only a gate does.
- `blocked` with `open_questions` goes to the user. The gateway does not answer for them.
- A file outside `May change` in `files_changed` is a failed attempt.

## Run state: `.specify/orchestrator/run.json`

Written only by `.claude/kit/kit run`. Never edit it by hand and never let an agent edit it.

```json
{
  "version": 1,
  "sprint": "Sprint 12: Order archive",
  "plan": "requirements/sprints/sprint-12.md",
  "started": "2026-12-27T09:00:00Z",
  "stories": [
    {
      "id": "US-003", "order": 1, "title": "Create an order", "file": "requirements/user-stories/US-003-create-an-order.md",
      "status": "building", "needs": [], "use_cases": ["UC-01"],
      "feature": "specs/004-create-order", "note": null,
      "tasks": [
        {
          "id": "T004", "phase": "Phase 2: Foundational", "parallel": false,
          "description": "Add archive scope to app/models/order.rb", "files": ["app/models/order.rb"],
          "agent": "model-agent", "status": "green", "attempts": 0,
          "gate": "specs passed: spec/models/order_spec.rb"
        }
      ]
    }
  ]
}
```

The trace is this file read downwards: use case → story → task → files (spec files included). `kit run report --trace` prints it.

### Story states

| State | Meaning | Set by |
|---|---|---|
| `waiting` | not started | `run start` |
| `set_aside` | not ready; its open questions are in `note` | `run story <id> set_aside --note ...` |
| `building` | in work | `run story <id> building`, or the first gate that passes |
| `done` | every task done, reviewed and validated | `run story <id> done`; refused while a task is not done |
| `failed` | a task failed twice | `run fail` |
| `blocked` | needs a story that failed or is blocked | the kit, by itself |

A story that needs a story that is set aside stays `waiting` and is passed over; the stories after it go on in sprint order.

### Task states

| State | Meaning | Reached through |
|---|---|---|
| `pending` | not started | `run tasks` |
| `red` | its spec exists and fails | `run red` |
| `green` | its specs pass | `run green` |
| `done` | specs pass, RuboCop is clean, no Rails best practices warning in the task's files | `run done` |
| `failed` | two attempts failed | `run fail`, twice |

A task ticked `[X]` in `tasks.md` when it is first read is `done`. A task whose agent is `main` goes from `pending` to `done`. Reading `tasks.md` again keeps the state of every task already known.
