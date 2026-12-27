# frozen_string_literal: true

require "json"

module Kit
  # Specs, RuboCop and (when the application has its config) rails_best_practices in one answer:
  # the gate between two steps of a task.
  class Check
    include Output

    OFFENSE_LIMIT = 20
    DETAIL_LIMIT = 600
    SPEC_PATH = %r{(\A|/)spec/|_spec\.rb(:\d+)?\z}
    RUBY_FILE = /(\.(rb|rake|gemspec)|(\A|\/)(Gemfile|Rakefile))\z/
    HELP = <<~TEXT
      usage: #{BIN} check [path ...]
        path  spec files (file, file:line, directory) go to RSpec; Ruby files and directories go to RuboCop
              no spec path: the whole suite; no path at all: the whole suite and the whole project
      rails_best_practices also runs when the application has config/rails_best_practices.yml;
      its warnings in the paths that are not specs count
      output: the `specs` answer, one `rubocop:` line with its offenses, the `practices` answer,
              then `check: pass` or `check: fail`
      exit: 0 all pass, 1 one of them fails or could not run, 2 usage error
      examples:
        #{BIN} check
        #{BIN} check spec/models/user_spec.rb app/models/user.rb
    TEXT

    # After `run`: true when specs and RuboCop both passed.
    attr_reader :passed

    def initialize(out:, runner:, root:)
      @out = out
      @runner = runner
      @root = root
    end

    def run(args)
      return usage(HELP) if args.include?("--help")

      flag = args.find { |arg| arg.start_with?("-") }
      return unknown_flag(flag, "check", []) if flag

      @args_empty = args.empty?
      specs = Specs.new(out: @out, runner: @runner, root: @root)
      spec_paths = args.grep(SPEC_PATH)
      specs.run(spec_paths)
      clean = rubocop(args)
      sound = practices(args - spec_paths)
      # A project without any spec yet has nothing to fail; a named spec path without examples is a mistake.
      green = specs.result == :passed || (specs.result == :empty && spec_paths.empty?)
      @passed = green && clean && sound
      @out.puts "check: #{@passed ? 'pass' : 'fail'}"
      @passed ? 0 : 1
    end

    private

    # Runs only in an application that has config/rails_best_practices.yml. Spec-only paths have nothing to review.
    def practices(paths)
      return true unless Practices.configured?(@root)
      return true if paths.empty? && !@args_empty

      Practices.new(out: @out, runner: @runner, root: @root).run(paths).zero?
    end

    def rubocop(args)
      paths = args.map { |path| path.sub(/:\d+\z/, "") }.select { |path| path.match?(RUBY_FILE) || File.extname(path).empty? }.uniq
      return skipped if paths.empty? && !args.empty?

      stdout, stderr, = @runner.call("bundle", "exec", "rubocop", "--format", "json", *paths)
      report = parse(stdout) or return no_report(stdout, stderr)
      offenses = report["files"].flat_map { |file| file["offenses"].map { |offense| row(file, offense) } }
      count = report.dig("summary", "inspected_file_count").to_i
      @out.puts "rubocop: #{count} file#{'s' unless count == 1}, #{offenses.length} offense#{'s' unless offenses.length == 1}"
      offense_table(offenses, paths) unless offenses.empty?
      offenses.empty?
    end

    def skipped
      @out.puts "rubocop: skipped, no Ruby file in the paths"
      true
    end

    def parse(text)
      data = JSON.parse(text)
      data if data.is_a?(Hash) && data["files"].is_a?(Array)
    rescue JSON::ParserError
      nil
    end

    def no_report(stdout, stderr)
      detail = cause(stdout, stderr, DETAIL_LIMIT)
      @out.puts "error: rubocop did not produce a report"
      @out.puts "detail: #{quote(detail)}" unless detail.empty?
      @out.puts "help: check that rubocop is in the Gemfile; `bundle exec rubocop` shows the raw output"
      false
    end

    def row(file, offense)
      ["#{file['path']}:#{offense.dig('location', 'line')}", offense["cop_name"], flatten(offense["message"])]
    end

    def offense_table(offenses, paths)
      shown = offenses.first(OFFENSE_LIMIT)
      @out.puts "count: #{shown.length} of #{offenses.length} total" if shown.length < offenses.length
      table("offenses", %w[location cop message], shown)
      fix = ["bundle exec rubocop -a", *paths].join(" ")
      table("help", nil, [["Hand the files to lint-agent, or run `#{fix}` for the safe fixes"]])
    end
  end
end
