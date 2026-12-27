---
paths:
  - "app/**/*.rb"
  - "app/**/*.erb"
  - "config/routes.rb"
  - "db/migrate/**/*.rb"
  - "db/seeds.rb"
  - "config/rails_best_practices.yml"
---

# Rails Best Practices

The application follows the checks of [rails_best_practices](https://github.com/flyerhzm/rails_best_practices) that are switched on in `config/rails_best_practices.yml`. Applies only when that file exists in the application, and only to Rails code: Ruby and ERB files. It does not apply to JavaScript, CSS or the kit's own scripts.

- **Write to the practices.** Before writing a model, controller, view, route, mailer or migration, know the checks in `config/rails_best_practices.yml` for that layer and write code that passes them
- **Check your own work.** After changing files under `app/`, `config/routes.rb` or `db/`, run `.claude/kit/kit practices <the files you changed>` and fix every warning in them before you report the work as done
- **The kit decides where code goes.** The tool names the smell; where its message names a place this kit does not use, the table below gives the place
- **Fix the code, not the config.** Never switch a check off, add `ignored_files`, or add an inline disable comment to get rid of a warning. If a warning is wrong for this application, say so and let the user decide
- **Details of a practice.** The review file named after it under `.claude/vendors/rails_best_practices/lib/rails_best_practices/reviews/` describes what is checked. It is a reference; do not run or install anything from that folder

## Where the kit puts the code

| The tool says | What it found | Fix in this kit |
|---|---|---|
| `move model logic into model` | A controller action works on one record many times | A service (`app/services/`), called from the controller |
| `replace complex creation with factory method` | A controller sets several attributes, then saves | A service; a form object when several models are involved |
| `add model virtual attribute` | A controller splits or joins params before assigning | A form object (`app/forms/`) |
| `use observer` | A model callback sends mail | A service sends it. Callbacks only normalise data |
| `move code into model` | A view repeats a condition on one record | A policy for "may the user", a presenter for display logic |
| `move code into helper` | A view builds option lists or other data inline | A presenter or a ViewComponent |
| `move code into controller` | A view runs a finder | The controller loads it, through `policy_scope` or a query object |
| `move finder to named_scope` | A controller chains query conditions | A model scope; a query object (`app/queries/`) when it is complex |
| `use scope access` | A controller compares the record's owner with the current user | `authorize` with a policy and `policy_scope` |
| `check 'save' return value or use 'save!'` | The result of a save, update or destroy is ignored | Branch on the result and return a failure Result, or use the bang method inside a transaction |
| `always add db index` | A foreign key or polymorphic pair has no index | Add the index in a migration (`.claude/rules/migrations.md`) |

Every other message means what it says: fix it where it is reported.
