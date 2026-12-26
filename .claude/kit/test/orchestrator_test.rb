# frozen_string_literal: true

# Run with: ruby .claude/kit/test/orchestrator_test.rb

require "minitest/autorun"
require "json"
require "stringio"
require "tmpdir"
require_relative "../lib/cli"

class OrchestratorTest < Minitest::Test
  PASSING = { "examples" => [{ "status" => "passed" }],
              "summary" => { "duration" => 0.5, "example_count" => 1, "failure_count" => 0, "pending_count" => 0 } }.freeze
  FAILING = { "examples" => [{ "status" => "failed", "full_description" => "Order archives", "file_path" => "./spec/models/order_spec.rb",
                               "line_number" => 5, "exception" => { "class" => "NameError", "message" => "uninitialized constant Order" } }],
              "summary" => { "duration" => 0.5, "example_count" => 1, "failure_count" => 1, "pending_count" => 0 } }.freeze
  CLEAN = { "files" => [{ "path" => "app/models/order.rb", "offenses" => [] }], "summary" => { "inspected_file_count" => 1 } }.freeze
  DIRTY = { "files" => [{ "path" => "app/models/order.rb",
                          "offenses" => [{ "cop_name" => "Style/StringLiterals", "message" => "Prefer double-quoted strings.", "location" => { "line" => 3 } }] }],
            "summary" => { "inspected_file_count" => 1 } }.freeze
  TASKS = <<~TEXT
    # Tasks: Archive order

    ## Phase 1: Setup

    - [X] T001 Add archive route in `config/routes.rb`

    ## Phase 2: Foundational

    - [ ] T002 Add archived_at to orders in db/migrate/20260101000000_add_archived_at_to_orders.rb
    - [ ] T003 [P] [US1] Write Order model spec in `spec/models/order_spec.rb`
    - [ ] T004 [US1] Add archive scope to app/models/order.rb
    - [ ] T005 [US1] Add a Turbo Stream response for the archive action in app/views/orders/archive.turbo_stream.erb
    - [ ] T006 Write the release note
  TEXT

  def setup
    @dir = Dir.mktmpdir
    @commands = []
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def write(path, text)
    full = File.join(@dir, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, text)
    path
  end

  def story(id, needs: "None", use_cases: "UC-01", status: "Ready")
    write("requirements/user-stories/#{id}-some-title.md", <<~TEXT)
      # #{id}: Title of #{id}

      | Field | Value |
      |---|---|
      | Story ID | #{id} |
      | Story Points | 3 |
      | Status | #{status} |
      | Dependencies | #{needs} |
      | Use Cases | #{use_cases} |
    TEXT
  end

  def plan(*ids)
    write("requirements/use-cases/UC-01-archive.md", "# UC-01: Archive\n\n## UC-02: Restore\n") unless File.exist?(File.join(@dir, "requirements/use-cases"))
    write("sprint.md", "# Sprint 12\n\n#{ids.each_with_index.map { |id, index| "#{index + 1}. #{id}" }.join("\n")}\n")
  end

  # Runs the CLI with a fake command runner: `rspec` is the report RSpec would write, `rubocop` the JSON it would print.
  def kit(*argv, rspec: PASSING, rubocop: CLEAN, practices: [])
    out = StringIO.new
    runner = lambda do |*command|
      @commands << command
      File.write(command[command.index("--output-file") + 1], JSON.generate(practices)) if command.include?("--output-file") && practices
      File.write(command[command.index("--out") + 1], JSON.generate(rspec)) if command.include?("--out") && rspec
      [command.include?("rubocop") ? JSON.generate(rubocop) : "", "", true]
    end
    code = Kit::CLI.new(out: out, runner: runner, root: @dir).run(argv)
    [out.string, code]
  end

  def run_json
    JSON.parse(File.read(File.join(@dir, ".specify/orchestrator/run.json")))
  end

  def started_run
    story("US-001")
    story("US-002", needs: "US-001")
    story("US-003", needs: "None")
    kit("run", "start", plan("US-001", "US-002", "US-003"))
    write("specs/001/tasks.md", TASKS)
    kit("run", "tasks", "US-001", "specs/001/tasks.md")
  end

  # --- stories ---

  def test_stories_prints_the_plan_in_the_given_order
    story("US-001")
    story("US-003", needs: "US-001", use_cases: "UC-01, UC-02")
    out, code = kit("stories", plan("US-001", "US-003"))
    assert_equal 0, code
    assert_includes out, "sprint: Sprint 12"
    assert_includes out, "plan: sound, 2 stories in build order"
    assert_includes out, "stories[2]{order,id,title,status,points,needs,use_cases}:"
    assert_includes out, "  2,US-003,Title of US-003,Ready,3,US-001,UC-01 UC-02"
  end

  def test_stories_never_reorders_and_reports_a_story_placed_before_one_it_needs
    story("US-001")
    story("US-003", needs: "US-001")
    out, code = kit("stories", plan("US-003", "US-001"))
    assert_equal 1, code
    assert_includes out, "plan: 1 problem;"
    assert_includes out, "  1,US-003"
    assert_includes out, "  US-003,\"is placed before US-001, which it needs\""
  end

  def test_stories_reports_missing_story_use_case_and_duplicate
    story("US-001", use_cases: "UC-09")
    out, code = kit("stories", plan("US-001", "US-002", "US-001"))
    assert_equal 1, code
    assert_includes out, "US-001,is listed 2 times in the sprint plan"
    assert_includes out, "US-002,has no story file under requirements/user-stories"
    assert_includes out, "realises UC-09, which has no use case under requirements/use-cases"
  end

  def test_stories_reports_a_circle_once
    story("US-001", needs: "US-002")
    story("US-002", needs: "US-001")
    out, code = kit("stories", plan("US-001", "US-002"))
    assert_equal 1, code
    assert_equal 1, out.scan("circle of stories").length
    assert_includes out, "US-001 -> US-002 -> US-001"
  end

  def test_stories_needed_story_outside_the_sprint_must_be_done
    story("US-001", status: "Draft")
    story("US-002", needs: "US-001")
    out, code = kit("stories", plan("US-002"))
    assert_equal 1, code
    assert_includes out, "needs US-001, which is not in this sprint and not Done"

    story("US-001", status: "Done")
    assert_equal 0, kit("stories", plan("US-002")).last
  end

  def test_stories_takes_ids_without_a_plan_file_and_does_not_match_longer_ids
    story("US-001")
    story("US-0011")
    plan
    out, code = kit("stories", "US-001")
    assert_equal 0, code
    assert_includes out, "sprint: Stories US-001"
    assert_includes out, "plan: sound, 1 story in build order"
  end

  def test_stories_usage_and_missing_plan
    assert_equal 2, kit("stories").last
    assert_equal 2, kit("stories", "--fast").last
    out, code = kit("stories", "nowhere.md")
    assert_equal 1, code
    assert_includes out, "error: sprint plan not found: nowhere.md"
    out, code = kit("stories", write("empty.md", "# Sprint 13\n"))
    assert_equal 1, code
    assert_includes out, "the sprint plan lists no stories"
  end

  # --- check ---

  def test_check_passes_when_specs_and_rubocop_pass
    out, code = kit("check", "spec/models/order_spec.rb:5", "app/models/order.rb")
    assert_equal 0, code
    assert_equal "rspec: 1 example, 0 failed, 0 pending (0.5s)\nrubocop: 1 file, 0 offenses\ncheck: pass\n", out
    assert_equal %w[bundle exec rspec spec/models/order_spec.rb:5], @commands[0].first(4)
    assert_equal %w[bundle exec rubocop --format json spec/models/order_spec.rb app/models/order.rb], @commands[1]
  end

  def test_check_fails_on_offenses_and_lists_them
    out, code = kit("check", rubocop: DIRTY)
    assert_equal 1, code
    assert_includes out, "rubocop: 1 file, 1 offense\n"
    assert_includes out, "offenses[1]{location,cop,message}:"
    assert_includes out, "  \"app/models/order.rb:3\",Style/StringLiterals,Prefer double-quoted strings."
    assert_includes out, "check: fail"
  end

  def test_check_fails_on_failing_specs_or_a_missing_rubocop_report
    assert_equal 1, kit("check", rspec: FAILING).last
    out, code = kit("check", rubocop: "not a report")
    assert_equal 1, code
    assert_includes out, "error: rubocop did not produce a report"
  end

  def test_check_skips_rubocop_for_paths_without_ruby
    out, code = kit("check", "app/views/orders/show.html.erb")
    assert_equal 0, code
    assert_includes out, "rubocop: skipped, no Ruby file in the paths"
    assert_equal 1, @commands.length
  end

  # --- practices ---

  def warning(path, line, message)
    { "filename" => File.join(@dir, path), "line_number" => line.to_s, "message" => message }
  end

  def test_practices_needs_the_config_of_the_application
    out, code = kit("practices")
    assert_equal 1, code
    assert_includes out, "error: config/rails_best_practices.yml not found"
    assert_empty @commands
  end

  def test_practices_lists_warnings_with_paths_from_the_application_root
    write("config/rails_best_practices.yml", "")
    found = [warning("app/models/order.rb", 3, "default_scope is evil"), warning("app/controllers/orders_controller.rb", 9, "Don't rescue Exception")]
    out, code = kit("practices", practices: found)
    assert_equal 1, code
    assert_includes out, "rails_best_practices: 2 warnings\n"
    assert_includes out, "warnings[2]{location,practice}:"
    assert_includes out, "  \"app/models/order.rb:3\",default_scope is evil"
    command = @commands.first
    assert_equal %w[bundle exec rails_best_practices . --silent --without-color --config config/rails_best_practices.yml --format json], command.first(10)
    refute_includes command, "--load-plugins"
  end

  def test_practices_shows_only_the_paths_asked_for_and_passes_when_they_are_clean
    write("config/rails_best_practices.yml", "")
    found = [warning("app/models/order.rb", 3, "default_scope is evil"), warning("app/models/order_item.rb", 4, "law of demeter")]
    out, code = kit("practices", "app/models/order.rb:3", practices: found)
    assert_equal 1, code
    assert_includes out, "rails_best_practices: 1 warning in app/models/order.rb (2 in the whole application)"
    refute_includes out, "order_item"
    out, code = kit("practices", "app/controllers/", practices: found)
    assert_equal 0, code
    assert_equal "rails_best_practices: 0 warnings in app/controllers (2 in the whole application)\n", out
    assert_equal "rails_best_practices: 0 warnings\n", kit("practices").first
  end

  def test_practices_truncates_and_reports_a_tool_that_did_not_run
    write("config/rails_best_practices.yml", "")
    found = (1..5).map { |line| warning("app/models/order.rb", line, "law of demeter") }
    out, = kit("practices", "--limit", "2", practices: found)
    assert_includes out, "count: 2 of 5 total"
    assert_includes out, "warnings[2]{location,practice}:"
    out, code = kit("practices", practices: nil)
    assert_equal 1, code
    assert_includes out, "error: rails_best_practices did not produce a report"
    assert_includes out, "gem \"rails_best_practices\""
    assert_equal 2, kit("practices", "--limit", "none").last
    assert_equal 2, kit("practices", "--loud").last
  end

  def test_check_includes_practices_only_when_the_application_has_the_config
    kit("check", "spec/models/order_spec.rb", "app/models/order.rb")
    assert(@commands.none? { |command| command.include?("rails_best_practices") })

    write("config/rails_best_practices.yml", "")
    found = [warning("app/models/order.rb", 3, "default_scope is evil")]
    out, code = kit("check", "spec/models/order_spec.rb", "app/models/order.rb", practices: found)
    assert_equal 1, code
    assert_includes out, "rails_best_practices: 1 warning in app/models/order.rb"
    assert_includes out, "check: fail"
    out, code = kit("check", "spec/models/order_spec.rb", "app/models/order_item.rb", practices: found)
    assert_equal 0, code
    assert_includes out, "rails_best_practices: 0 warnings in app/models/order_item.rb (1 in the whole application)\ncheck: pass"
    assert_equal 1, kit("check", practices: found).last
  end

  def test_check_with_only_spec_paths_does_not_run_practices
    write("config/rails_best_practices.yml", "")
    out, code = kit("check", "spec/models/order_spec.rb")
    assert_equal 0, code
    refute_includes out, "rails_best_practices"
  end

  # --- run: start, status ---

  def test_run_start_writes_the_state_and_names_the_next_step
    story("US-001", status: "Done")
    story("US-002", needs: "US-001")
    out, code = kit("run", "start", plan("US-001", "US-002"))
    assert_equal 0, code
    assert_includes out, "stories: 1 done, 1 waiting (2 total)"
    assert_includes out, "next: US-002 has no tasks yet"
    assert_equal %w[done waiting], run_json["stories"].map { |item| item["status"] }
    assert_equal ["UC-01"], run_json["stories"][1]["use_cases"]
  end

  def test_run_start_refuses_an_unsound_plan_and_a_second_run
    story("US-001", needs: "US-002")
    story("US-002")
    out, code = kit("run", "start", plan("US-001", "US-002"))
    assert_equal 1, code
    assert_includes out, "is placed before US-002"
    refute File.exist?(File.join(@dir, ".specify/orchestrator/run.json"))

    kit("run", "start", plan("US-002"))
    out, code = kit("run", "start", plan("US-002"))
    assert_equal 1, code
    assert_includes out, "error: a run already exists"
    out, code = kit("run", "start", plan("US-002"), "--new")
    assert_equal 0, code
    assert_match(/^archived: \.specify\/orchestrator\/run-\d+\.json$/, out)
  end

  def test_run_without_a_state_file_says_how_to_start
    out, code = kit("run", "status")
    assert_equal 1, code
    assert_includes out, "error: no run in .specify/orchestrator/run.json"
    assert_equal 2, kit("run", "jump").last
    assert_equal 2, kit("run", "status", "--loud").last
  end

  # --- run: tasks and routing ---

  def test_run_tasks_reads_tasks_and_routes_each_by_the_routing_table
    started_run
    tasks = run_json["stories"][0]["tasks"]
    assert_equal %w[T001 T002 T003 T004 T005 T006], tasks.map { |task| task["id"] }
    assert_equal %w[main migration-agent rspec-agent model-agent turbo-agent general-purpose], tasks.map { |task| task["agent"] }
    assert_equal "done", tasks[0]["status"]
    assert_equal "Phase 2: Foundational", tasks[2]["phase"]
    assert tasks[2]["parallel"]
    assert_equal ["spec/models/order_spec.rb"], tasks[2]["files"]
    assert_equal "Write Order model spec in spec/models/order_spec.rb", tasks[2]["description"]
  end

  def test_run_tasks_keeps_the_state_of_known_tasks
    started_run
    kit("run", "red", "US-001", "T003", "spec/models/order_spec.rb", rspec: FAILING)
    kit("run", "tasks", "US-001", "specs/001/tasks.md")
    assert_equal "red", run_json["stories"][0]["tasks"][2]["status"]
  end

  # --- run: gates ---

  def test_red_gate_needs_a_failing_spec
    started_run
    out, code = kit("run", "red", "US-001", "T003", "spec/models/order_spec.rb", rspec: PASSING)
    assert_equal 1, code
    assert_includes out, "gate: refused; the spec passes before the code is written"
    assert_equal "pending", run_json["stories"][0]["tasks"][2]["status"]

    assert_equal 1, kit("run", "red", "US-001", "T003", "spec/models/order_spec.rb", rspec: nil).last
    out, code = kit("run", "red", "US-001", "T003", "spec/models/order_spec.rb", rspec: FAILING)
    assert_equal 0, code
    assert_includes out, "gate: pass; T003 is red"
    assert_includes out, "next: US-001 T002 (migration-agent, pending)"
    assert_equal "red", run_json["stories"][0]["tasks"][2]["status"]
    assert_equal "building", run_json["stories"][0]["status"]
    assert_equal 2, kit("run", "red", "US-001", "T003").last
  end

  def test_green_and_done_gates_need_passing_checks
    started_run
    out, code = kit("run", "green", "US-001", "T004", "spec/models/order_spec.rb", rspec: FAILING)
    assert_equal 1, code
    assert_includes out, "gate: refused; the specs do not pass; T004 stays pending"
    assert_equal 0, kit("run", "green", "US-001", "T004", "spec/models/order_spec.rb").last
    out, code = kit("run", "done", "US-001", "T004", "spec/models/order_spec.rb", "app/models/order.rb", rubocop: DIRTY)
    assert_equal 1, code
    assert_includes out, "gate: refused; the check does not pass; T004 stays green"
    out, code = kit("run", "done", "US-001", "T004", "spec/models/order_spec.rb", "app/models/order.rb")
    assert_equal 0, code
    assert_includes out, "gate: pass; T004 is done"
    assert_includes out, "next: US-001 T002 (migration-agent, pending)"
    assert_includes kit("run", "done", "US-001", "T004").first, "error: T004 is done; a finished task is not moved again"
  end

  def test_second_failed_attempt_fails_the_story_and_blocks_those_that_need_it
    started_run
    out, code = kit("run", "fail", "US-001", "T004", "--note", "scope returns nil")
    assert_equal 0, code
    assert_includes out, "T004 attempt 1 of 2 failed"
    out, = kit("run", "fail", "US-001", "T004")
    assert_includes out, "task: T004 failed after 2 attempts"
    assert_includes out, "story: US-001 is failed"
    assert_includes out, "blocked: US-002"
    assert_includes out, "next: US-003 has no tasks yet"
    assert_equal %w[failed blocked waiting], run_json["stories"].map { |item| item["status"] }
  end

  # --- run: story ---

  def test_story_is_done_only_when_every_task_is_done
    started_run
    out, code = kit("run", "story", "US-001", "done")
    assert_equal 1, code
    assert_includes out, "error: US-001 still has 5 tasks not done: T002 T003 T004 T005 T006"
    assert_includes kit("run", "story", "US-002", "done").first, "US-002 has no tasks recorded"
    %w[T002 T003 T004 T005 T006].each { |task| kit("run", "done", "US-001", task) }
    out, code = kit("run", "story", "US-001", "done", "--note", "reviewed", "--feature", "specs/001")
    assert_equal 0, code
    assert_includes out, "next: US-002 has no tasks yet"
    assert_equal "specs/001", run_json["stories"][0]["feature"]
  end

  def test_set_aside_story_holds_back_only_the_stories_that_need_it
    started_run
    out, = kit("run", "story", "US-001", "set_aside", "--note", "2 open questions")
    assert_includes out, "next: US-003 has no tasks yet"
    out, = kit("run", "status")
    assert_includes out, "  2,US-002,waiting,0/0,US-001,waits for a story that is set aside"
    assert_equal 2, kit("run", "story", "US-001", "finished").last
    assert_equal 1, kit("run", "story", "US-009", "done").last
  end

  # --- run: status of one story, report ---

  def test_status_of_one_story_lists_its_tasks
    started_run
    out, code = kit("run", "status", "US-001")
    assert_equal 0, code
    assert_includes out, "tasks[6]{id,phase,parallel,agent,status,attempts,files}:"
    assert_includes out, "  T003,\"Phase 2: Foundational\",true,rspec-agent,pending,0,spec/models/order_spec.rb"
    assert_includes kit("run", "status", "US-002").first, "tasks: 0 tasks read yet"
  end

  def test_report_shows_use_cases_built_and_the_trace
    started_run
    out, code = kit("run", "report")
    assert_equal 0, code
    assert_includes out, "use_cases[1]{id,state,stories}:"
    assert_includes out, "  UC-01,partly built,US-001=waiting US-002=waiting US-003=waiting"
    refute_includes out, "trace["
    out, = kit("run", "report", "--trace")
    assert_includes out, "trace[6]{use_cases,story,task,status,files}:"
    assert_includes out, "  UC-01,US-001,T004,pending,app/models/order.rb"
  end
end
