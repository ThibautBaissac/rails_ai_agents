# frozen_string_literal: true

require_relative "sprint"

module Kit
  # Checks a sprint plan and prints its stories in build order.
  class Stories
    include Output

    HELP = <<~TEXT
      usage: #{BIN} stories <sprint plan file | US-id ...>
        sprint plan file  Markdown file: a title, then the story ids in build order
        US-id ...         build these stories in this order, without a plan file
      checks: every story and use case exists, no story is placed before one it needs, no circle of stories
      output: order, id, title, status, points, needs (stories), use_cases
      exit: 0 the plan is sound, 1 it has problems, 2 usage error
      examples:
        #{BIN} stories requirements/sprints/sprint-12.md
        #{BIN} stories US-003 US-001
    TEXT

    def initialize(out:, runner:, root:)
      @out = out
      @root = root
    end

    def run(args)
      return usage(HELP) if args.include?("--help")

      flag = args.find { |arg| arg.start_with?("-") }
      return unknown_flag(flag, "stories", []) if flag
      return usage_error("a sprint plan file or story ids are needed", "#{BIN} stories requirements/sprints/sprint-12.md") if args.empty?

      sprint = Stories.load(args, root: @root, out: @out) or return 1
      print_sprint(sprint)
    end

    # The sprint, or nil after printing why the plan file cannot be read.
    def self.load(args, root:, out:)
      Sprint.new(args, root: root)
    rescue SystemCallError
      out.puts "error: sprint plan not found: #{args.first}"
      out.puts "help: give the path of the sprint plan from the project root, or story ids such as US-001 US-002"
      nil
    end

    def print_sprint(sprint)
      @out.puts "sprint: #{sprint.title}"
      count = sprint.stories.length
      if sprint.sound?
        @out.puts "plan: sound, #{count} stor#{count == 1 ? 'y' : 'ies'} in build order"
      else
        @out.puts "plan: #{sprint.problems.length} problem#{'s' unless sprint.problems.length == 1}; nothing is built until the plan is fixed"
      end
      story_table(sprint.stories) unless sprint.stories.empty?
      return 0 if sprint.sound?

      table("problems", %w[story problem], sprint.problems)
      table("help", nil, [["Fix the sprint plan or the story files, then run this again. The order is never changed for you"]])
      1
    end

    private

    def story_table(stories)
      table("stories", %w[order id title status points needs use_cases],
            stories.map do |story|
              [story.order, story.id, story.title, story.status, story.points, list(story.needs), list(story.use_cases)]
            end)
    end

    def list(ids)
      ids.empty? ? "none" : ids.join(" ")
    end
  end
end
