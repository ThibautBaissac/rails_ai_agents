# Rails AI Agents

A production-ready Claude Code setup for Ruby on Rails development: **19 specialized agents**, **30 slash commands** (including the [SDD kit](#spec-driven-development-sdd-kit) and the [`/orchestrate` gateway](#orchestrator-orchestrate)), **19 skills**, **15 rules** (12 path-scoped + 3 always-on), **1 MCP**, and **6 lifecycle hooks**. Drop it into your project and your AI assistant instantly knows Rails conventions, TDD workflows, and production patterns.

Also includes:
- [`/orchestrate`](#orchestrator-orchestrate) — one gateway that builds the user stories of a sprint plan in the given order, with the agents working in tandem.
- [Spec Driven Development (SDD) kit](#spec-driven-development-sdd-kit) — a full specification-to-implementation pipeline + lightweight mode for bug fixes.
- a separate 37signals-style conventions pack (`.claude_37signals/`) for teams that prefer rich models + Minitest over the default layered setup.
- Claude Code Extensibility Guide
- and more!


## Latest Updates

- Add caveman rule with full intensity level (token reduction)
- Add plan, review, and PR artifact commands.
- Add tmux session launcher script for Rails development.

## Quick Start

```bash
# Most projects: copy the default .claude/ directory into your Rails project
cp -r .claude/ /path/to/your-rails-app/.claude/
```

| If you want... | Copy |
|---|---|
| Default setup (layered architecture, RSpec, Pundit, PostgreSQL) | `.claude/` |
| 37signals-style conventions (rich models, concerns, Minitest) | `.claude_37signals/` **instead of** `.claude/` |
| Spec Driven Development commands (`/sdd:*`, `/sdd-change:*`) | `.specify/` in addition to your chosen `.claude*` pack |
| [rails_best_practices](#rails-best-practices-configrails_best_practicesyml) checks, tuned to this kit | `config/rails_best_practices.yml` into your app's `config/`, and add the gem |
| Statusline | `statusline/` |
| Sentry integration | `mcp/sentry_monitor/` |

`.specify/` is optional unless you want the SDD workflow. `.claude_37signals/` is currently a conventions pack (instructions, agents, skills, rules, settings), while the slash-command set documented below lives under `.claude/commands/`.

## OpenAI Codex and GitHub Copilot Support

This repo includes a practical setup for both OpenAI Codex and GitHub Copilot (including different Copilot-backed models such as GPT, Claude, and Gemini), while keeping `.claude/` as the canonical source.

- `AGENTS.md` is the shared high-level project instruction file.
- `.agents/skills/` is the mirrored skills directory used by Codex and reusable from Copilot.
- `.claude/skills/` remains the canonical source for shared skills.
- `.github/copilot-instructions.md` is the Copilot entrypoint.
- `.github/instructions/claude-rules/` contains generated path-scoped bridge files that point back to `.claude/rules/`.

Because Codex skill discovery is currently unreliable with symlinks, this repo includes a local sync script that copies Claude skills into real directories:

```bash
scripts/sync_claude_skills_to_codex.sh
scripts/sync_claude_rules_to_copilot.sh
```

Run these scripts after adding, removing, or renaming any skill or rule. If Codex or Copilot is already running, restart or reload the chat session to pick up updates.

## What's Inside

### Agents (`.claude/agents/`)

19 specialist agents, each with `permissionMode: acceptEdits`, `memory: project`, `maxTurns` limits, and WHEN/WHEN NOT descriptions for auto-delegation.

| Agent | Domain | Model |
|---|---|---|
| `model-agent` | ActiveRecord models, validations, associations, scopes | sonnet |
| `controller-agent` | Thin RESTful controllers, strong params, Pundit | sonnet |
| `service-agent` | Service objects, Result pattern, SOLID | sonnet |
| `migration-agent` | Safe, reversible database migrations | haiku |
| `policy-agent` | Pundit authorization policies | sonnet |
| `form-agent` | Multi-model forms, wizard forms | sonnet |
| `query-agent` | Complex queries, N+1 prevention | sonnet |
| `presenter-agent` | View logic separation with SimpleDelegator | sonnet |
| `viewcomponent-agent` | Reusable, tested UI components | sonnet |
| `job-agent` | Background jobs with Solid Queue | sonnet |
| `mailer-agent` | ActionMailer with previews and templates | sonnet |
| `turbo-agent` | Turbo Frames, Streams, Drive | sonnet |
| `stimulus-agent` | Stimulus controllers | sonnet |
| `tailwind-agent` | Tailwind CSS styling | sonnet |
| `rspec-agent` | RSpec tests | sonnet |
| `implementation-agent` | TDD GREEN phase orchestrator (worktree isolation) | sonnet |
| `tdd-refactoring-agent` | TDD REFACTOR phase | sonnet |
| `lint-agent` | RuboCop linting and auto-correction | haiku |
| `database-reviewer` | PostgreSQL query optimization, schema design, performance | sonnet |

### Commands (`.claude/commands/`)

30 slash commands across 4 namespaces. See also [SDD commands](#sdd-commands-claudecommandssdd) below.

#### Standalone (11)

| Command | Purpose |
|---|---|
| `/orchestrate` | The one gateway: takes a sprint plan, story ids or any request and runs the right flow with the right agents. See [Orchestrator](#orchestrator-orchestrate) |
| `/user-story` | Writes implementation-ready user stories, one file per story, asking questions first |
| `/srs` | Writes a requirements specification with numbered requirements, rules and use cases |
| `/story-next` | Lists the stories that can be built next (read-only) |
| `/feature-spec` | Structured interview to write a complete spec with Gherkin scenarios |
| `/feature-spec-review` | Scores specs, identifies gaps, generates missing scenarios |
| `/feature-plan` | Converts spec into TDD implementation plan with PR breakdown |
| `/feature-tdd-implementation` | Guides full Red-Green-Refactor TDD workflow |
| `/frame-problem` | Reframes vague requests into clear problems |
| `/prompt-improver` | Scores and rewrites vague prompts into specific, actionable ones |
| `/catchup` | "Welcome back" report on a feature branch — commits, authors, themes, and risks since the dev's last contribution |

#### Sentry Commands (`.claude/commands/sentry/`)

| Command | Purpose |
|---|---|
| `/sentry:monitor` | Check for new production errors and propose fixes |
| `/sentry:fix-error` | Launch a background agent in an isolated worktree to fix a Sentry error |
| `/sentry:fix-status` | List all active Sentry fix branches and their status |
| `/sentry:report` | Generate a markdown summary of Sentry error status for standups or PRs |
| `/sentry:resolve` | Resolve, ignore, or reopen a Sentry issue after a fix is deployed |

### Skills (`.claude/skills/`)

19 skills with reference docs. Two patterns: **task skills** (user-invocable workflows) and **knowledge skills** (auto-loaded conventions).

| Skill | Type | Purpose |
|---|---|---|
| `code-review` | Task | SOLID analysis, N+1 detection, anti-patterns (read-only) |
| `security-audit` | Task | OWASP Top 10 audit with Brakeman (runs with opus) |
| `accessibility-review` | Task | WCAG 2.2 AA audit with axe-core / Lighthouse / Pa11y, progressive-disclosure references for ARIA patterns and Rails snippets (runs with opus) |
| `codex-review` | Task | Independent second opinion from OpenAI Codex CLI on plans, diffs, or specs |
| `story-readiness` | Task | Decides whether a story or spec can be built as written: Ready, Ready with questions, Not ready (read-only) |
| `dependabot-review` | Task | Reviews Dependabot gem upgrade PRs for breaking changes and merge readiness |
| `behavioral-guidelines` | Knowledge | Guidelines to reduce common LLM coding mistakes (auto-loaded) |
| `rails-architecture` | Knowledge | Layered architecture decisions (runs with opus) |
| `postgres-patterns` | Knowledge | PostgreSQL query optimization, schema design, indexing, and security |
| `authentication-flow` | Knowledge | Rails 8 built-in authentication |
| `caching-strategies` | Knowledge | Fragment, Russian doll, low-level caching |
| `performance-optimization` | Knowledge | N+1 detection, query optimization |
| `extraction-timing` | Knowledge | When and how to extract services, queries, concerns |
| `action-cable-patterns` | Knowledge | WebSocket real-time features |
| `active-storage-setup` | Knowledge | File uploads and variants |
| `api-versioning` | Knowledge | RESTful API design |
| `i18n-patterns` | Knowledge | Internationalization |
| `solid-queue-setup` | Knowledge | Background job configuration |
| `rails-concern` | Knowledge | Shared behavior with concerns |

### Rules (`.claude/rules/`)

15 rules: 12 path-scoped (auto-load when Claude works on matching files) and 3 always-on.

#### Path-scoped (12)

| Rule | Scoped to |
|---|---|
| `models.md` | `app/models/**`, `spec/models/**`, `spec/factories/**` |
| `controllers.md` | `app/controllers/**`, `spec/requests/**` |
| `services.md` | `app/services/**`, `spec/services/**` |
| `queries.md` | `app/queries/**`, `spec/queries/**` |
| `policies.md` | `app/policies/**`, `spec/policies/**` |
| `jobs.md` | `app/jobs/**`, `spec/jobs/**` |
| `mailers.md` | `app/mailers/**`, `spec/mailers/**` |
| `migrations.md` | `db/migrate/**`, `db/schema.rb` |
| `views.md` | `app/views/**`, `app/components/**`, `app/presenters/**` |
| `testing.md` | `spec/**` |
| `anti-patterns.md` | `app/**/*.rb`, `spec/**/*.rb` |
| `rails-best-practices.md` | `app/**/*.rb`, `app/**/*.erb`, `config/routes.rb`, `db/migrate/**`, `db/seeds.rb` (only when the app has `config/rails_best_practices.yml`) |

#### Always-on (3)

| Rule | Purpose |
|---|---|
| `principles.md` | KISS, DRY, YAGNI, SRP, and Rails architecture principles |
| `cli.md` | Rails CLI commands reference (dev server, tests, db, generators) |
| `cli-tools.md` | Preferred CLI tools: `rg` over `grep`, `fd` over `find` |

### Hooks (`.claude/settings.json`)

| Hook | Event | What it does |
|---|---|---|
| **SessionStart** | Session begins | Injects project context (branch, Ruby/Rails version, pending migrations) |
| **SessionStart** | Session begins | Clones the repositories in `.claude/vendors.yaml` on the first run, then prints where each one applies |
| **PostToolUse** | After Edit/Write | Auto-formats Ruby files with RuboCop |
| **PreToolUse** | Before Bash | Blocks destructive commands (rm -rf, DROP TABLE, force push to main) |
| **TaskCompleted** | Task marked done | Quality gate: reminds to run tests and linting |
| **Stop** | Response ends | Desktop notification |

### Settings

- **Agent Teams** enabled (`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS`)
- **JSON Schema** for editor autocomplete
- **Smart model routing**: opus for architecture/security, sonnet for coding, haiku for linting

### Statusline (`statusline/`)

A two-line statusline that surfaces the signals you actually need while working: git state, model, and usage budgets.

![Statusline](statusline/screenshot.png)

- **Line 1** — current branch (with a `✗` marker when the working tree is dirty), model name, and reasoning effort level
- **Line 2** — context window usage, 5-hour rate-limit usage with reset countdown, 7-day rate-limit usage with reset countdown
- **Color-coded thresholds** — green under 50%, yellow 50–79%, red at 80%+ so you can see budget pressure at a glance

Wire it up in `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash /absolute/path/to/statusline/statusline.sh"
  }
}
```

## Spec Driven Development (SDD) Kit

A structured specification-to-implementation pipeline powered by 11 slash commands. SDD enforces a disciplined workflow: define what you're building before writing code, validate requirements quality, then implement from a task plan.

### SDD Commands (`.claude/commands/sdd/`)

| Command | Purpose |
|---|---|
| `/sdd:constitution` | Create or update the project constitution — core principles and governance rules |
| `/sdd:specify` | Generate a feature specification from a natural language description |
| `/sdd:clarify` | Ask up to 5 targeted questions to reduce ambiguity in the spec |
| `/sdd:spec-review` | Adversarial review of the spec from security, performance, edge-case, scalability, and compliance perspectives |
| `/sdd:checklist` | Generate a requirements quality checklist |
| `/sdd:plan` | Create a technical implementation plan with research, data model, and contracts |
| `/sdd:tasks` | Break the plan into dependency-ordered, executable tasks organized by user story |
| `/sdd:analyze` | Read-only consistency analysis across spec, plan, and tasks |
| `/sdd:implement` | Execute the task plan phase-by-phase with progress tracking |
| `/sdd:implement-subagents` | Same as implement, but spawns a fresh-context subagent per task to prevent context rot on large features |
| `/sdd:validate` | Post-implementation drift detection — verifies code implements what the spec promises (4-layer hybrid, no annotations needed) |

### SDD Workflow

```
/sdd:constitution                  # 1. Define project principles (once)
/sdd:specify user authentication   # 2. Write the feature spec
/sdd:clarify                       # 3. Resolve ambiguities (optional)
/sdd:spec-review                   # 4. Adversarial review from 5 perspectives (optional)
/sdd:checklist security            # 5. Validate requirements quality (optional)
/sdd:plan                          # 6. Generate technical plan + data model
/sdd:tasks                         # 7. Break into ordered tasks
/sdd:analyze                       # 8. Cross-artifact consistency check
/sdd:implement                     # 9. Execute tasks with verification
# Or for large features:
/sdd:implement-subagents           # 9. Fresh-context subagent per task (prevents context rot)
/sdd:validate                      # 10. Verify implementation matches spec (post-implementation)
```

Each command hands off to the next via suggested prompts. The pipeline creates a `specs/<branch-name>/` directory with all artifacts:

```
specs/001-user-auth/
├── spec.md           # Feature specification (/sdd:specify)
├── plan.md           # Implementation plan (/sdd:plan)
├── research.md       # Technical research & decisions (/sdd:plan)
├── data-model.md     # Entity definitions (/sdd:plan)
├── quickstart.md     # Integration scenarios (/sdd:plan)
├── contracts/        # Route and API contracts (/sdd:plan)
├── tasks.md          # Executable task list (/sdd:tasks)
├── checklists/       # Requirements quality checklists (/sdd:checklist)
└── validation-report.md  # Post-implementation drift report (/sdd:validate)
```

### SDD Infrastructure (`.specify/`)

The `.specify/` directory contains the scaffolding that powers SDD commands. It is optional for normal prompting; you only need it for the `/sdd:*` and `/sdd-change:*` workflows:

- **`templates/`** — Markdown templates for specs, plans, tasks, checklists, constitutions, and agent context files
- **`scripts/bash/`** — Shell scripts for branch creation, prerequisite checking, plan setup, and agent context updates
- **`memory/`** — Persistent project state (constitution, lessons learned across features)
- **`init-options.json`** — Configuration (branch numbering mode, AI agent type)

SDD supports extensibility via `.specify/extensions.yml` for before/after hooks on any command, template overrides in `.specify/templates/overrides/`, and presets in `.specify/presets/`.

### Key SDD Concepts

- **Constitution** — Non-negotiable project principles validated at every planning gate
- **Lessons Learned** — Cross-feature learnings accumulate in `.specify/memory/lessons-learned.md` and feed into future planning and implementation
- **Adversarial Spec Review** — `/sdd:spec-review` challenges the spec from security, performance, edge-case, scalability, and compliance perspectives before planning begins
- **Specs are stakeholder-facing** — No implementation details; focus on WHAT and WHY
- **Checklists are "unit tests for English"** — They validate requirements quality, not implementation correctness
- **Tasks organized by user story** — Each story is independently implementable and testable (MVP-first)
- **Fresh-context implementation** — `/sdd:implement-subagents` spawns a clean subagent per task, preventing context rot on large features
- **Post-implementation validation** — `/sdd:validate` uses a 4-layer hybrid approach (structural scan, test mapping, AI semantic analysis, acceptance test generation) to verify the code matches the spec — works on day one, no code annotations needed

### SDD Small-Change (Lightweight Mode)

For bug fixes and small features that don't need the full SDD ceremony. Three commands, no plan, no checklists, no analysis — just specify, task, implement.

#### Commands (`.claude/commands/sdd-change/`)

| Command | Purpose |
|---|---|
| `/sdd-change:specify` | Create a minimal change spec (problem, fix, acceptance criteria, files affected) |
| `/sdd-change:tasks` | Generate a flat 3-8 task list from the change spec |
| `/sdd-change:implement` | Execute tasks sequentially with validation |

#### Workflow

```
/sdd-change:specify Fix login timeout — sessions expire after 5min instead of 30
/sdd-change:tasks
/sdd-change:implement
```

#### When to Use Which

| Situation | Use |
|---|---|
| Bug fix, patch, tweak | `/sdd-change:specify` |
| New feature, multi-story epic | `/sdd:specify` |
| Refactor touching 1-3 files | `/sdd-change:specify` |
| Refactor touching 6+ files | `/sdd:specify` |

The lightweight pipeline warns you if your change looks too complex (>3 acceptance criteria or >6 files affected) and suggests switching to the full pipeline.

## Orchestrator (`/orchestrate`)

One command in front of everything else. It takes a sprint plan and carries its user stories, **in the order of the plan**, to reviewed and tested code. A single request (a feature, a small change, a production error, a review, a question) enters through the same command and is sent to the flow that fits. The agents, skills, rules and every `/sdd:*`, `/sdd-change:*` and `/sentry:*` command are unchanged and still work on their own.

```bash
/user-story requirements/billing.md            # write the stories (or bring your own in the same format)
/orchestrate requirements/sprints/sprint-12.md # build them in the order of the sprint plan
/orchestrate US-003 US-001                     # or name the stories and their order directly
/orchestrate                                   # continue an interrupted run
```

| Stage | What happens | Decided by |
|---|---|---|
| Intake | Sprint plan, stories and use cases are read and checked: every id exists, no story before one it needs, no circle | `kit stories` (exit code) |
| Readiness | Each story is checked; one that is not ready is set aside with its questions | `story-readiness` skill |
| Approval | Build order, flow per story and stories set aside are shown; nothing is written before a yes | you |
| Build | Per story: `/sdd:specify` → `plan` → `tasks`, then each task goes RED (`rspec-agent`), GREEN (the layer's agent), CLEAN (`lint-agent`); `tdd-refactoring-agent` after each phase | `kit run red`, `green`, `done` (exit codes) |
| Close | `code-review`, `security-audit`, `database-reviewer` for migrations, `/sdd:validate` against the story and its use cases | `kit run story <id> done`, refused while a task is open |
| Report | Stories and use cases built, failed, blocked or set aside, with the trace use case → story → task → files | `kit run report --trace` |

- **Order:** the sprint plan's order is the build order. Links between stories (`Dependencies`) and to use cases (`Use Cases`) are checked and traced, never used to reorder. A conflict stops the run before any code
- **Tandem:** every agent gets the same handoff form and returns the same report form. An agent's "done" moves nothing; the gate's exit code does
- **Failure:** a task gets two attempts. The second failure fails its story, writes a lesson to `.specify/memory/lessons-learned.md` and blocks the stories that need it; the others go on in order
- **Resume:** the state is in `.specify/orchestrator/run.json`. Call `/orchestrate` again and it continues at the next open task

| File | Holds |
|---|---|
| `.claude/commands/orchestrate.md` | The gateway |
| `.claude/orchestrator/intake.md` | Layout of the sprint plan; the story fields and use case ids that are read |
| `.claude/orchestrator/routing.md` | The one task-to-agent table; `kit run tasks` reads it |
| `.claude/orchestrator/contracts.md` | Handoff and report forms, the `run.json` format, story and task states |
| `docs/orchestrator/orchestrator.pdf` | Five diagrams: gateway, pipeline, task loop, task states, sprint plan and trace |

Limits: the gateway is a set of instructions that a model follows; the checks, gates and state file are code. It runs in the main session, because a subagent cannot start other agents. `/sdd:implement-subagents` and `implementation-agent` keep their own routing tables for use outside the gateway.

## Vendors (`.claude/vendors.yaml`)

Third-party repositories the agents use as read-only references. The file lists each repository with its URL and a pinned commit. Nothing from them is copied into the kit.

```yaml
vendors:
  axi:
    url: https://github.com/kunchenguid/axi.git
    ref: 15742d1e10b0e04949ea830eeea0d9204d5762c9   # full commit SHA; branches and tags are refused
    paths: [/LICENSE, /.agents/skills/axi/]         # optional: check out only these paths
    apply:
      - stage: review
        when: the diff touches a script or tool that an agent will run
        read: .agents/skills/axi/SKILL.md
```

- **First run:** the SessionStart hook runs `ruby .claude/hooks/vendors.rb sync`, which clones each repository into `.claude/vendors/<name>` at its commit. Later sessions find the clone and only print the table. The folder is git-ignored
- **Use:** the hook prints an `apply` table (vendor, stage, when, file). `.claude/rules/vendors.md` tells the agents to read that file before matching work at that stage, and that the kit's own rules win on conflict
- **Unchanged:** the clone is never edited. A clone with local edits is reported as `modified` and the command exits with 1
- **Update:** change `ref`, then run `ruby .claude/hooks/vendors.rb sync`. `ruby .claude/hooks/vendors.rb` shows the state without changing anything
- **Add a vendor:** add an entry with `url`, `ref` and `apply`. Read the repository at that commit first: the agents will follow the file you point them to
- **Remove:** delete the entry and its folder under `.claude/vendors/`. With no entries the hook prints one line

| Vendor | What the kit takes from it |
|---|---|
| [axi](https://github.com/kunchenguid/axi) | Ten principles for scripts and tools that agents run (compact output, small default fields, truncation, totals, clear empty states, structured errors, no prompts). Applied when planning, writing and reviewing rake tasks, scripts, hooks, CLIs and MCP tools, so their output costs fewer tokens and needs fewer follow-up calls |
| [rails_best_practices](https://github.com/flyerhzm/rails_best_practices) | The description of each Rails practice it checks (models, controllers, views, routes, mailers, migrations). Read when planning and reviewing such code and when a warning needs explaining. The checks themselves run from the gem in the application; see [Rails best practices](#rails-best-practices-configrails_best_practicesyml) |

Needs `git` and `ruby` on the PATH. Without network access the clone fails, the session continues, and the kit works as before.

## Rails best practices (`config/rails_best_practices.yml`)

The kit adopts [rails_best_practices](https://github.com/flyerhzm/rails_best_practices) without a new agent: the existing agents write to its checks and the existing gate runs them.

```bash
cp config/rails_best_practices.yml /path/to/your-rails-app/config/   # the path the tool reads by default
# in the application's Gemfile:  gem "rails_best_practices", group: :development
.claude/kit/kit practices                       # all warnings, as location and practice
.claude/kit/kit practices app/models/order.rb   # only the warnings in the files you changed
```

| Piece | What it does |
|---|---|
| `config/rails_best_practices.yml` | The checks that are on, grouped by layer, with the reason for each one that is off: style checks (RuboCop owns style), unused-method checks (too many false findings for a gate), Capistrano and Sprockets checks (not in this stack). `CheckSaveReturnValue` and `CheckDestroyReturnValue` are on, beyond the tool's default set |
| `.claude/rules/rails-best-practices.md` | Loads for every agent that works on Ruby or ERB files under `app/`, on `config/routes.rb` or on `db/` (not for JavaScript or CSS): write to the checks, run `kit practices` on the files you changed, fix the code and never the config. Its table says where this kit puts the code when the tool says "into model", "into helper" or "use observer": a service, a form object, a policy, a presenter or a ViewComponent |
| `.claude/vendors.yaml` | Pins the repository as a read-only reference: the README and one review file per practice, for planning, reviewing and explaining a warning |
| `.claude/kit/kit practices` | Runs the gem with the application's config and prints only location and practice. The whole application is analysed; path arguments filter the answer |
| `.claude/kit/kit check` | Includes the practices when the application has the config, so the `done` gate of `/orchestrate` refuses a task whose files have a warning |

Without `config/rails_best_practices.yml` in the application nothing changes: the rule does not apply and `kit check` does not run the tool. With the file but without the gem, `kit check` fails and says which line to add to the Gemfile. The kit never passes `--load-plugins`, which would run Ruby code from the analysed project.

## Kit commands (`.claude/kit/`)

Wrappers around everyday commands that give an agent a short, structured answer instead of the raw output. Built to the [axi](https://github.com/kunchenguid/axi) principles. Ruby standard library only; `.claude/rules/cli.md` tells the agents to prefer them.

| Command | What the agent reads |
|---|---|
| `.claude/kit/kit specs [path] [--full] [--fail-fast] [--only-failures]` | `rspec: 212 examples, 2 failed, 1 pending (14.2s)`, then one row per failure: location, example, error (first 300 characters). `--full` gives the whole message and the application's backtrace lines |
| `.claude/kit/kit routes [text ...] [--limit N]` | `count: 7 of 143 total`, then verb, path, action, helper for the routes that contain every text. No match prints `routes: 0 of 143 routes match "invoices"` |
| `.claude/kit/kit practices [path ...] [--limit N]` | `rails_best_practices: 2 warnings in app/models (5 in the whole application)`, then location and practice per warning. Needs `config/rails_best_practices.yml` in the application |
| `.claude/kit/kit check [path ...]` | The `specs` answer, `rubocop: 3 files, 0 offenses` with one row per offense, the `practices` answer when the application has its config, then `check: pass` or `check: fail`. The gate between two steps of a task |
| `.claude/kit/kit stories <sprint plan \| US-id ...>` | `plan: sound, 3 stories in build order`, then order, id, title, status, points, needs, use cases. Problems (missing story or use case, a story placed before one it needs, a circle) are listed and exit with 1 |
| `.claude/kit/kit run <command>` | State of a sprint run in `.specify/orchestrator/run.json`: `start`, `status`, `story`, `tasks`, the gates `red`, `green`, `done`, `fail`, and `report`. Every answer ends with a `next:` line |
| `.claude/kit/kit` | What the tool is and its commands; `<command> --help` for flags and examples |

- Exit codes: 0 success, 1 failed specs or a command that could not run, 2 usage error. Unknown flags are refused, never ignored
- Errors are printed on stdout as `error:`, `detail:` and `help:` lines, without the backtrace
- `specs` runs `bundle exec rspec` with the JSON formatter; `routes` reads `bin/rails routes --expanded`. Neither changes how specs or routes behave
- `practices` runs `bundle exec rails_best_practices . --format json` with `config/rails_best_practices.yml`
- `check` runs `bundle exec rubocop --format json` and never corrects anything; `run` moves a task only when RSpec or the check gives the result its gate asks for
- Tests: `ruby .claude/kit/test/kit_test.rb` and `ruby .claude/kit/test/orchestrator_test.rb`

## Scripts (`scripts/`)

| Script | Purpose |
|---|---|
| `start_rails_tmux.sh` | Open (or reuse) a tmux session with a three-pane main-vertical layout: editor on the left, `bin/dev` (or `bin/rails server`) top-right, `bin/rails console` bottom-right. Idempotent — re-running attaches to the existing session and auto-restarts any pane that has dropped back to a shell prompt. |
| `sync_claude_skills_to_codex.sh` | Mirror `.claude/skills/` into `.agents/skills/` for OpenAI Codex compatibility |
| `sync_claude_rules_to_copilot.sh` | Generate `.github/instructions/claude-rules/` bridge files from `.claude/rules/` for GitHub Copilot |

## MCP Servers (`mcp/`)

Custom MCP servers that extend Claude Code with external integrations.

| Server | Purpose | Docs |
|--------|---------|------|
| [`sentry_monitor`](mcp/sentry_monitor/) | Exposes Sentry production errors as Claude Code tools — query issues, map stack traces to local files, detect new errors with persistent state tracking, PII redaction by default | [README](mcp/sentry_monitor/README.md) |

## Documentation

| Document | Purpose |
|---|---|
| [Your First SDD Feature](docs/your-first-sdd-feature.md) | Step-by-step onboarding walkthrough for new developers using the SDD kit |
| [SDD Team Scalability Analysis](docs/sdd-team-scalability-analysis.md) | Risks, gaps, and roadmap for scaling SDD to a 30-developer team |
| [Rails Development Principles](docs/rails-development-principles.md) | Universal software principles, Rails doctrine, modern Rails 8 architecture, testing, security, and performance |
| [Prompt Engineering for Claude Code](docs/prompt-engineering-for-claude-code.md) | Writing effective prompts for Claude Code in web development, with Rails-specific patterns |
| [Claude Code Extensibility Guide](docs/claude-code-extensibility-guide.md) | All extension mechanisms: CLAUDE.md, skills, hooks, subagents, Agent Teams, MCP servers, and plugins |
| [Claude Code Frontmatter Reference](docs/claude-code-frontmatter-reference.md) | YAML frontmatter syntax for configuring agents, skills, and commands in `.claude/` files |
| [MCP Servers for Rails](docs/mcp-servers-rails-guide.md) | Extending Claude Code with Model Context Protocol servers for Rails, databases, and APIs |
| [PRD Best Practices](docs/prd-best-practices.md) | Writing effective Product Requirements Documents in agile, AI-in-the-loop environments |
| [Technical Design Documents](docs/technical-design-document.md) | TDDs, ADRs, and Engineering RFCs for agentic SDLC teams |
| [Design Specifications](docs/design-specification.md) | UI/UX design specs and API specifications (OpenAPI) for frontend/backend contracts |
| [Specification Document Hierarchy](docs/specification-document-hierarchy.md) | Reference map showing which documents answer which core questions |
| [AI Terminology Glossary](docs/ai-glossary.md) | 289 AI/ML terms across 25 categories — also available as a [browsable HTML version](https://thibautbaissac.github.io/ai/glossary.html) |

## License

MIT
