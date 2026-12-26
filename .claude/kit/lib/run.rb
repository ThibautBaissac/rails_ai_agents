# frozen_string_literal: true

require "stringio"
require_relative "run_state"

module Kit
  # Keeps the state of a sprint run and moves a task forward only when its gate passes.
  class Run
    include Output

    TEXT_LIMIT = 100
    HELP = <<~TEXT
      usage: #{BIN} run <command>
        start <sprint plan | US-id ...> [--new]  check the plan and start a run; --new puts an existing run aside first
        status [US-id]                           the stories and what to do next; with an id, the tasks of that story
        story <US-id> <state> [--note text] [--feature dir]
                                                 state: #{RunState::STORY_STATES.join(', ')}
        tasks <US-id> <tasks.md>                 read the story's tasks; each gets its agent from routing.md
        red <US-id> <task> <spec path ...>       gate: the new spec must fail; the task becomes red
        green <US-id> <task> [path ...]          gate: the specs must pass; the task becomes green
        done <US-id> <task> [path ...]           gate: the check (specs, RuboCop, practices) must pass; the task becomes done
        fail <US-id> <task> [--note text]        count a failed attempt; the second one fails the task and its story
        report [--trace]                         stories and use cases built; --trace adds use case, story, task, files
      state file: #{RunState::PATH}
      exit: 0 done, 1 a gate refused or the command could not run, 2 usage error
      examples:
        #{BIN} run start requirements/sprints/sprint-12.md
        #{BIN} run red US-003 T004 spec/models/order_spec.rb
        #{BIN} run done US-003 T005 spec/models/order_spec.rb app/models/order.rb
    TEXT

    def initialize(out:, runner:, root:)
      @out = out
      @runner = runner
      @root = root
    end

    def run(args)
      name, *rest = args
      return usage(HELP) if name.nil? || args.include?("--help")
      return usage_error("unknown run command #{name}", "#{BIN} run --help lists the commands") unless COMMANDS.include?(name)

      @flags = {}
      rest = take_flags(rest, FLAGS.fetch(name, {})) or return 2
      return start(rest) if name == "start"

      @state = RunState.load(@root) or return no_run
      send(name == "fail" ? :fail_task : name, rest)
    end

    private

    COMMANDS = %w[start status story tasks red green done fail report].freeze
    # Flags per command; true when the flag takes a value.
    FLAGS = { "start" => { "--new" => false }, "story" => { "--note" => true, "--feature" => true },
              "fail" => { "--note" => true }, "report" => { "--trace" => false } }.freeze

    def take_flags(args, known)
      args = args.dup
      rest = []
      while (arg = args.shift)
        next rest << arg unless arg.start_with?("-")
        return unknown_flag(arg, "run", known.keys) && nil unless known.key?(arg)

        @flags[arg] = known[arg] ? args.shift : true
        return usage_error("#{arg} needs a value", "#{BIN} run --help") && nil if @flags[arg].nil?
      end
      rest
    end

    def no_run
      @out.puts "error: no run in #{RunState::PATH}"
      @out.puts "help: start one with `#{BIN} run start <sprint plan>`"
      1
    end

    # --- start, status ---

    def start(args)
      return usage_error("a sprint plan file or story ids are needed", "#{BIN} run start requirements/sprints/sprint-12.md") if args.empty?
      return run_exists if RunState.load(@root) && !@flags["--new"]

      sprint = Stories.load(args, root: @root, out: @out) or return 1
      return Stories.new(out: @out, runner: @runner, root: @root).print_sprint(sprint) unless sprint.sound?

      @out.puts "archived: #{RunState.archive(@root)}" if RunState.load(@root)
      @state = RunState.start(@root, sprint)
      @state.save
      status([])
    end

    def run_exists
      @out.puts "error: a run already exists in #{RunState::PATH}"
      @out.puts "help: `#{BIN} run status` continues it; add --new to put it aside and start again"
      1
    end

    def status(args)
      return story_status(args.first) if args.first

      @out.puts "sprint: #{@state.data['sprint']}"
      @out.puts "stories: #{counts(@state.stories.map { |story| story['status'] })} (#{@state.stories.length} total)"
      table("stories", %w[order id status tasks needs note],
            @state.stories.map { |story| [story["order"], story["id"], story["status"], progress(story), list(story["needs"]), note(story)] })
      @out.puts "next: #{next_step}"
      0
    end

    def story_status(id)
      story = find_story(id) or return 1
      @out.puts "story: #{id} #{story['title']} (#{story['status']})"
      @out.puts "feature: #{story['feature']}" if story["feature"]
      return (@out.puts "tasks: 0 tasks read yet; run `#{BIN} run tasks #{id} <tasks.md>`") || 0 if story["tasks"].empty?

      table("tasks", %w[id phase parallel agent status attempts files],
            story["tasks"].map { |task| task.values_at("id", "phase", "parallel", "agent", "status", "attempts") + [list(task["files"])] })
      0
    end

    def next_step
      story = @state.next_story
      return "none; the sprint is finished or every story left is set aside, failed or blocked. `#{BIN} run report` shows the result" unless story
      return "#{story['id']} has no tasks yet; run its SDD flow, then `#{BIN} run tasks #{story['id']} <tasks.md>`" if story["tasks"].empty?

      # A red spec task waits for the code it covers, so the tasks after it come first.
      open = story["tasks"].reject { |item| item["status"] == "done" }
      task = open.find { |item| !(item["status"] == "red" && item["agent"] == "rspec-agent") } || open.first
      return "#{story['id']} has every task done; review and validate it, then `#{BIN} run story #{story['id']} done`" unless task

      "#{story['id']} #{task['id']} (#{task['agent']}, #{task['status']}): #{head(task['description'], TEXT_LIMIT)}"
    end

    # --- story, tasks ---

    def story(args)
      id, status = args
      story = find_story(id) or return 1
      unless RunState::STORY_STATES.include?(status)
        return usage_error("unknown story state #{status.inspect}", "valid states: #{RunState::STORY_STATES.join(', ')}")
      end

      open = story["tasks"].reject { |task| task["status"] == "done" }
      return refuse("#{id} has no tasks recorded, so nothing shows it was built") if status == "done" && story["tasks"].empty?
      return refuse("#{id} still has #{open.length} task#{'s' unless open.length == 1} not done: #{open.map { |task| task['id'] }.join(' ')}") if status == "done" && open.any?

      story["status"] = status
      story["note"] = @flags["--note"] if @flags["--note"]
      story["feature"] = @flags["--feature"] if @flags["--feature"]
      blocked = @state.settle
      @state.save
      @out.puts "story: #{id} is #{status}"
      @out.puts "blocked: #{blocked.join(' ')}" unless blocked.empty?
      @out.puts "next: #{next_step}"
      0
    end

    def tasks(args)
      id, path = args
      story = find_story(id) or return 1
      return usage_error("the path of tasks.md is needed", "#{BIN} run tasks #{id} specs/001-archive-order/tasks.md") unless path

      @state.read_tasks(story, path)
      @state.save
      return refuse("no task lines (`- [ ] T001 ...`) found in #{path}") if story["tasks"].empty?

      @out.puts "tasks: #{story['tasks'].length} read for #{id}; #{counts(story['tasks'].map { |task| task['agent'] })}"
      story_status(id)
    rescue SystemCallError
      refuse("tasks file not found: #{path}")
    end

    # --- gates ---

    def red(args)
      target = gate_target(args) or return 1
      story, task, paths = target
      return usage_error("the spec path is needed", "#{BIN} run red #{args[0]} #{args[1]} spec/models/order_spec.rb") if paths.empty?

      specs = Specs.new(out: @out, runner: @runner, root: @root)
      specs.run(paths)
      return gate_refused("the spec passes before the code is written, so it does not test the new behaviour") if specs.result == :passed
      return gate_refused("RSpec did not run a failing example; see the lines above") unless specs.result == :failed

      move(story, task, "red", "specs failed as expected: #{paths.join(' ')}")
    end

    def green(args)
      target = gate_target(args) or return 1
      story, task, paths = target
      specs = Specs.new(out: @out, runner: @runner, root: @root)
      specs.run(paths)
      return gate_refused("the specs do not pass; #{task['id']} stays #{task['status']}") unless specs.result == :passed

      move(story, task, "green", "specs passed: #{paths.empty? ? 'whole suite' : paths.join(' ')}")
    end

    def done(args)
      target = gate_target(args) or return 1
      story, task, paths = target
      check = Check.new(out: @out, runner: @runner, root: @root)
      check.run(paths)
      return gate_refused("the check does not pass; #{task['id']} stays #{task['status']}") unless check.passed

      move(story, task, "done", "check passed: #{paths.empty? ? 'whole suite and project' : paths.join(' ')}")
    end

    def fail_task(args)
      target = gate_target(args) or return 1
      story, task, = target
      task["attempts"] += 1
      task["note"] = @flags["--note"] if @flags["--note"]
      return retry_once(task) if task["attempts"] < RunState::ATTEMPTS

      task["status"] = "failed"
      story["status"] = "failed"
      story["note"] = "#{task['id']} failed after #{task['attempts']} attempts"
      blocked = @state.settle
      @state.save
      @out.puts "task: #{task['id']} failed after #{task['attempts']} attempts"
      @out.puts "story: #{story['id']} is failed"
      @out.puts "blocked: #{blocked.join(' ')}" unless blocked.empty?
      @out.puts "help: write the lesson to .specify/memory/lessons-learned.md, then go on with the next story"
      @out.puts "next: #{next_step}"
      0
    end

    def retry_once(task)
      @state.save
      @out.puts "task: #{task['id']} attempt #{task['attempts']} of #{RunState::ATTEMPTS} failed; hand it over once more with the error in the handoff"
      0
    end

    def gate_target(args)
      id, task_id, *paths = args
      story = find_story(id) or return nil
      task = @state.task(story, task_id)
      return refuse("#{id} has no task #{task_id.inspect}; `#{BIN} run status #{id}` lists its tasks") && nil unless task
      return refuse("#{task_id} is #{task['status']}; a finished task is not moved again") && nil if %w[done failed].include?(task["status"])

      [story, task, paths]
    end

    def move(story, task, status, gate)
      task["status"] = status
      task["gate"] = gate
      story["status"] = "building" if story["status"] == "waiting"
      @state.save
      @out.puts "gate: pass; #{task['id']} is #{status}"
      @out.puts "next: #{next_step}"
      0
    end

    # --- report ---

    def report(_args)
      @out.puts "sprint: #{@state.data['sprint']}"
      @out.puts "stories: #{counts(@state.stories.map { |story| story['status'] })} (#{@state.stories.length} total)"
      table("stories", %w[order id title status tasks use_cases note],
            @state.stories.map { |story| [story["order"], story["id"], story["title"], story["status"], progress(story), list(story["use_cases"]), note(story)] })
      use_case_table
      trace_table if @flags["--trace"]
      0
    end

    def use_case_table
      by_use_case = @state.stories.flat_map { |story| story["use_cases"].map { |id| [id, story] } }.group_by(&:first)
      return @out.puts("use_cases: 0 use cases linked to the stories of this sprint") if by_use_case.empty?

      rows = by_use_case.sort.map do |id, pairs|
        stories = pairs.map(&:last)
        [id, built(stories), stories.map { |story| "#{story['id']}=#{story['status']}" }.join(" ")]
      end
      table("use_cases", %w[id state stories], rows)
      table("help", nil, [["State counts the stories of this sprint only. Add --trace for use case, story, task and files"]]) unless @flags["--trace"]
    end

    def built(stories)
      return "built" if stories.all? { |story| story["status"] == "done" }

      stories.any? { |story| story["status"] == "done" || story["tasks"].any? { |task| task["status"] == "done" } } ? "partly built" : "not started"
    end

    def trace_table
      rows = @state.stories.flat_map do |story|
        use_cases = list(story["use_cases"])
        story["tasks"].map { |task| [use_cases, story["id"], task["id"], task["status"], list(task["files"])] }
      end
      table("trace", %w[use_cases story task status files], rows)
    end

    # --- helpers ---

    def find_story(id)
      return usage_error("a story id is needed", "#{BIN} run --help") && nil unless id

      @state.story(id) || (refuse("#{id} is not in this run; it has #{@state.stories.map { |story| story['id'] }.join(' ')}") && nil)
    end

    def refuse(reason)
      @out.puts "error: #{reason}"
      1
    end

    def gate_refused(reason)
      @out.puts "gate: refused; #{reason}"
      1
    end

    def counts(values)
      values.tally.map { |value, count| "#{count} #{value}" }.join(", ")
    end

    def progress(story)
      "#{story['tasks'].count { |task| task['status'] == 'done' }}/#{story['tasks'].length}"
    end

    def note(story)
      story["note"] || (@state.waits_on_set_aside?(story) ? "waits for a story that is set aside" : "none")
    end

    def list(values)
      values.empty? ? "none" : values.join(" ")
    end
  end
end
