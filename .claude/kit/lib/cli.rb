# frozen_string_literal: true

require "open3"
require_relative "output"
require_relative "specs"
require_relative "routes"
require_relative "stories"
require_relative "practices"
require_relative "check"
require_relative "run"

# Wrappers around everyday Rails commands, and the checks and state of the /orchestrate gateway.
# Each prints a short, structured answer for an agent to read.
# Built to the principles in .claude/vendors/axi/.agents/skills/axi/SKILL.md.
#
# Exit codes: 0 success, 1 the command failed or specs failed, 2 usage error. All output goes to stdout.
module Kit
  class CLI
    include Output

    COMMANDS = {
      "specs" => [Specs, "Run RSpec; print the totals and only the failures"],
      "routes" => [Routes, "List routes as verb, path, action, helper; filter by text"],
      "practices" => [Practices, "rails_best_practices warnings as location and practice"],
      "check" => [Check, "Specs, RuboCop and rails_best_practices in one answer: the gate between two steps"],
      "stories" => [Stories, "Check a sprint plan; print its stories in build order"],
      "run" => [Run, "State of a sprint run; a task moves on only when its gate passes"]
    }.freeze

    def initialize(out: $stdout, runner: nil, root: Dir.pwd)
      @out = out
      @runner = runner || method(:capture)
      @root = root
    end

    def run(argv)
      name, *args = argv
      return home if name.nil? || %w[--help -h].include?(name)
      return version if %w[-v -V --version].include?(name)
      return unknown(name) unless COMMANDS.key?(name)

      COMMANDS[name].first.new(out: @out, runner: @runner, root: @root).run(args)
    end

    private

    def home
      @out.puts "bin: #{File.expand_path('../kit', __dir__).sub(Dir.home, '~')}"
      @out.puts "description: Short, structured output for agents: specs, routes, checks, sprint plans and run state"
      table("commands", %w[command does], COMMANDS.map { |name, (_, does)| ["#{BIN} #{name}", does] })
      table("help", nil, [["Run `#{BIN} <command> --help` for flags and examples"]])
      0
    end

    def version
      @out.puts VERSION
      0
    end

    def unknown(name)
      @out.puts "error: unknown command #{name}"
      @out.puts "help: valid commands: #{COMMANDS.keys.join(', ')}"
      2
    end

    def capture(*command)
      stdout, stderr, status = Open3.capture3(*command, chdir: @root)
      [stdout, stderr, status.success?]
    rescue Errno::ENOENT
      ["", "command not found: #{command.first}", false]
    end
  end
end
