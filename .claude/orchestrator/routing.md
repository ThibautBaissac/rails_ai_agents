# Routing: which agent takes which task

The one table `/orchestrate` routes by. `.claude/kit/kit run tasks` reads it and writes the agent on every task in `run.json`, so the choice is made by this file and not by judgment.

## How a task is matched

- Rows are tried from top to bottom. The first row that matches wins.
- A path pattern matches when one of the file paths in the task line fits it (`**/` covers any depth).
- `word: text` matches when the task text contains a word that starts with that text, in any case.
- A task that matches no row goes to `general-purpose`.

## Table

| Task target | Agent |
|---|---|
| `spec/**/*` | `rspec-agent` |
| `db/migrate/*` | `migration-agent` |
| `app/models/**/*` | `model-agent` |
| `app/services/**/*` | `service-agent` |
| `app/queries/**/*` | `query-agent` |
| `app/policies/**/*` | `policy-agent` |
| `app/controllers/**/*` | `controller-agent` |
| `app/forms/**/*` | `form-agent` |
| `app/presenters/**/*` | `presenter-agent` |
| `app/components/**/*` | `viewcomponent-agent` |
| `app/jobs/**/*` | `job-agent` |
| `app/mailers/**/*` | `mailer-agent` |
| `app/views/*_mailer/**/*` | `mailer-agent` |
| `app/javascript/controllers/**/*` | `stimulus-agent` |
| word: Turbo | `turbo-agent` |
| word: Tailwind | `tailwind-agent` |
| word: styl | `tailwind-agent` |
| `config/**/*` | `main` |
| `bin/*` | `main` |
| `Gemfile` | `main` |

## Agents that are not chosen from this table

| Agent | When the gateway calls it |
|---|---|
| `main` | Not an agent: the gateway does the task itself (routes, initializers, `bundle install`, `bin/rails db:migrate`) |
| `lint-agent` | CLEAN step of every task, on the files the task changed |
| `tdd-refactoring-agent` | After each phase, when its specs are green |
| `database-reviewer` | End of a story, when the story added or changed a migration |
| `implementation-agent` | Not used by the gateway: the gateway does its job (order, delegation, checks) itself |

## Changing the table

- Add a row for a new layer or agent here, nowhere else.
- `/sdd:implement-subagents` and `implementation-agent` carry their own, older tables for use outside the gateway. They were left as they are; when the two differ, this file decides inside `/orchestrate`.
