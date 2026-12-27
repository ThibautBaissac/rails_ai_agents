# frozen_string_literal: true

require "json"
require "tempfile"

module Kit
  # Runs RSpec and prints the totals, then only the failed examples.
  class Specs
    include Output

    FLAGS = %w[--full --fail-fast --only-failures].freeze
    ERROR_LIMIT = 300
    DETAIL_LIMIT = 600
    HELP = <<~TEXT
      usage: #{BIN} specs [path ...] [--full] [--fail-fast] [--only-failures]
        path             file, file:line or directory; default is the whole suite
        --full           whole failure message and application backtrace (default: first #{ERROR_LIMIT} characters)
        --fail-fast      stop at the first failure
        --only-failures  run only the examples that failed last time
      examples:
        #{BIN} specs
        #{BIN} specs spec/models/user_spec.rb:25 --full
        #{BIN} specs spec/services --fail-fast
    TEXT

    # After `run`: :passed, :failed, :empty (no examples) or :no_report (RSpec could not run).
    attr_reader :result

    def initialize(out:, runner:, root:)
      @out = out
      @runner = runner
      @root = root
    end

    def run(args)
      return usage(HELP) if args.include?("--help")

      flags, paths = args.partition { |arg| arg.start_with?("-") }
      unknown = flags.find { |flag| !FLAGS.include?(flag) }
      return unknown_flag(unknown, "specs", FLAGS) if unknown

      report, stdout, stderr = rspec(paths, flags - ["--full"])
      return no_report(stdout, stderr, paths) unless report

      print_report(report, paths, full: flags.include?("--full"))
    end

    private

    def rspec(paths, flags)
      Tempfile.create(["kit-rspec", ".json"]) do |file|
        file.close
        stdout, stderr, = @runner.call("bundle", "exec", "rspec", *paths, *flags, "--no-color", "--format", "json", "--out", file.path)
        [parse(File.read(file.path)), stdout, stderr]
      end
    end

    def parse(text)
      data = JSON.parse(text)
      data if data.is_a?(Hash) && data["summary"]
    rescue JSON::ParserError
      nil
    end

    def no_report(stdout, stderr, paths)
      detail = cause(stdout, stderr, DETAIL_LIMIT)
      @out.puts "error: rspec did not produce a report"
      @out.puts "detail: #{quote(detail)}" unless detail.empty?
      raw = ["bundle exec rspec", *paths].join(" ")
      @out.puts "help: check that `bundle install` has run and the path exists; `#{raw}` shows the raw output"
      @result = :no_report
      1
    end

    def print_report(report, paths, full:)
      summary = report["summary"]
      errors = summary["errors_outside_of_examples_count"].to_i
      failed = report["examples"].select { |example| example["status"] == "failed" }
      return no_examples(paths) if summary["example_count"].zero? && errors.zero?

      @out.puts summary_line(summary, errors)
      load_errors(report) if errors.positive?
      full ? failed.each { |example| failure_block(example) } : failure_table(failed)
      @result = failed.empty? && errors.zero? ? :passed : :failed
      @result == :passed ? 0 : 1
    end

    def no_examples(paths)
      @out.puts "rspec: 0 examples found in #{paths.empty? ? 'this project' : paths.join(' ')}"
      @result = :empty
      0
    end

    def summary_line(summary, errors)
      parts = ["#{summary['example_count']} example#{'s' unless summary['example_count'] == 1}", "#{summary['failure_count']} failed", "#{summary['pending_count']} pending"]
      parts << "#{errors} error#{'s' unless errors == 1} outside examples" if errors.positive?
      "rspec: #{parts.join(', ')} (#{summary['duration'].to_f.round(2)}s)"
    end

    def load_errors(report)
      # Lines that start with "#" are the backtrace of the load error.
      messages = Array(report["messages"]).map { |message| flatten(message.lines.reject { |line| line.lstrip.start_with?("#") }.join) }
      messages -= ["", "No examples found."]
      table("errors", nil, messages.map { |message| [head(message, DETAIL_LIMIT)] })
    end

    def failure_table(failed)
      return if failed.empty?

      table("failures", %w[location example error],
            failed.map { |example| [location(example), example["full_description"], head(flatten(message(example)), ERROR_LIMIT)] })
      table("help", nil, [["Run `#{BIN} specs #{location(failed.first)} --full` for the whole message and backtrace"]])
    end

    def failure_block(example)
      @out.puts "failure:"
      @out.puts "  location: #{location(example)}"
      @out.puts "  example: #{example['full_description']}"
      @out.puts "  error:"
      message(example).gsub(/\e\[[0-9;]*m/, "").each_line { |line| @out.puts "    #{line.rstrip}" }
      lines = backtrace(example)
      @out.puts "  backtrace[#{lines.length}]:"
      lines.each { |line| @out.puts "    #{line}" }
    end

    def location(example)
      "#{example['file_path'].to_s.delete_prefix('./')}:#{example['line_number']}"
    end

    def message(example)
      exception = example["exception"] || {}
      text = exception["message"].to_s.strip
      exception["class"].to_s.start_with?("RSpec::Expectations") ? text : "#{exception['class']}: #{text}"
    end

    # Lines from the application, not from gems. Falls back to the top of the raw backtrace.
    def backtrace(example)
      lines = Array(example.dig("exception", "backtrace"))
      own = lines.select { |line| line.start_with?("./", @root) }
      (own.empty? ? lines : own).first(10)
    end
  end
end
