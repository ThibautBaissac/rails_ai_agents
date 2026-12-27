# CLI Commands

## Development Server
```bash
bin/dev                                          # Start all services (Foreman/Procfile.dev)
bin/rails server                                 # Rails only (port 3000)
bin/rails server -p 4000                         # Custom port
bin/rails server -b 0.0.0.0                      # Bind to all interfaces
lsof -i :3000                                    # Check what's using port 3000
kill -9 $(lsof -t -i :3000)                      # Force kill process on port 3000
cat tmp/pids/server.pid                          # Show stored server PID
rm tmp/pids/server.pid                           # Remove stale PID file
```

## Tests (RSpec)

Prefer the kit wrapper: it prints the totals and only the failures. Use raw `rspec` when you need its full output.

```bash
.claude/kit/kit specs                            # Full suite: one line when green
.claude/kit/kit specs spec/models/user_spec.rb:25 --full   # Whole message and backtrace of one failure
.claude/kit/kit specs spec/services --fail-fast  # Also: --only-failures
.claude/kit/kit check spec/models/user_spec.rb app/models/user.rb   # Specs, RuboCop and Rails best practices in one answer; exit 0 only when all pass
bundle exec rspec                                # Full suite
bundle exec rspec spec/models/                   # Directory
bundle exec rspec spec/models/user_spec.rb       # Single file
bundle exec rspec spec/models/user_spec.rb:25    # Single example (line)
bundle exec rspec --fail-fast                    # Stop on first failure
bundle exec rspec --only-failures                # Re-run failures
bundle exec rspec --format documentation         # Verbose output
```

## Linting (RuboCop)
```bash
bundle exec rubocop -a                           # Auto-fix safe cops
bundle exec rubocop -A                           # Auto-fix all (including unsafe)
bundle exec rubocop app/models/                  # Specific directory
bundle exec rubocop --only Style/StringLiterals   # Single cop
```

## Security
```bash
bin/brakeman --no-pager                          # Static analysis
bundle exec bundler-audit check --update         # Gem vulnerabilities
```

## Database
```bash
bin/rails db:create                              # Create database
bin/rails db:migrate                             # Run pending migrations
bin/rails db:rollback                            # Undo last migration
bin/rails db:rollback STEP=3                     # Undo last 3 migrations
bin/rails db:migrate:status                      # Show migration status
bin/rails db:seed                                # Run seeds
bin/rails db:reset                               # Drop, create, migrate, seed
bin/rails db:schema:load                         # Load schema.rb (skip migrations)
```

## Generators
```bash
bin/rails g model User name:string email:string  # Model + migration + factory
bin/rails g migration AddRoleToUsers role:integer # Migration only
bin/rails g controller Users index show           # Controller + views + routes
bin/rails destroy model User                      # Undo generator
```

## Rails Console
```bash
bin/rails console                                # IRB with app loaded
bin/rails console --sandbox                      # Auto-rollback on exit
.claude/kit/kit routes user                      # Preferred: verb, path, action, helper; filtered, with the total
bin/rails routes                                 # All routes
bin/rails routes -g user                         # Filter routes by pattern
```

## Solid Queue (Background Jobs)
```bash
bin/rails solid_queue:start                      # Start queue worker
```

## Assets & Dependencies
```bash
bundle install                                   # Install gems
bundle update <gem>                              # Update specific gem
bin/importmap pin <package>                      # Add JS dependency
bin/importmap unpin <package>                    # Remove JS dependency
```

## Debugging
```bash
bin/rails runner "puts User.count"               # Run one-off script
bin/rails dbconsole                              # Direct database CLI (psql)
bin/rails middleware                              # List middleware stack
bin/rails stats                                  # Code statistics
```

## Rails Best Practices
```bash
.claude/kit/kit practices                        # All warnings: location and practice (needs config/rails_best_practices.yml)
.claude/kit/kit practices app/models/user.rb app/controllers   # Only the warnings in these paths
bundle exec rails_best_practices .               # Raw output of the tool
```

## Sprint Runs (`/orchestrate`)
```bash
.claude/kit/kit stories requirements/sprints/sprint-12.md   # Check a sprint plan; stories in build order
.claude/kit/kit run status                       # Where the run stands and what is next
.claude/kit/kit run status US-003                # The tasks of one story, with agent and state
.claude/kit/kit run report --trace               # Stories and use cases built; use case, story, task, files
```

Only `/orchestrate` moves a run forward (`run start`, `story`, `tasks`, `red`, `green`, `done`, `fail`). Never edit `.specify/orchestrator/run.json` by hand.
