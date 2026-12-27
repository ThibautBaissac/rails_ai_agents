# frozen_string_literal: true

require "json"
require "tempfile"

module Kit
  # Runs rails_best_practices with the application's config/rails_best_practices.yml and prints the warnings.
  class Practices
    include Output

    CONFIG = "config/rails_best_practices.yml"
    LIMIT = 30
    DETAIL_LIMIT = 600
    FLAGS = %w[--limit].freeze
    HELP = <<~TEXT
      usage: #{BIN} practices [path ...] [--limit N]
        path       show only the warnings in these files or folders; the whole application is always analysed,
                   because several checks compare files with each other
        --limit N  most warnings to print (default: #{LIMIT})
      needs: #{CONFIG} in the application, and the rails_best_practices gem in its Gemfile
      output: location (file:line) and practice; where the practice names a model, helper or observer,
              .claude/rules/rails-best-practices.md says where this kit puts that code
      exit: 0 no warning in the paths, 1 warnings or the tool could not run, 2 usage error
      examples:
        #{BIN} practices
        #{BIN} practices app/controllers app/models/order.rb
    TEXT

    # After `run`: true when the tool ran and found nothing in the paths.
    attr_reader :passed

    def self.configured?(root)
      File.exist?(File.join(root, CONFIG))
    end

    def initialize(out:, runner:, root:)
      @out = out
      @runner = runner
      @root = root
    end

    def run(args)
      return usage(HELP) if args.include?("--help")

      paths, limit, error = parse_args(args)
      return error if error
      return no_config unless Practices.configured?(@root)

      warnings, stdout, stderr = analyse
      return no_report(stdout, stderr) unless warnings

      print_warnings(warnings, paths, limit)
    end

    private

    def parse_args(args)
      args = args.dup
      paths = []
      limit = LIMIT
      while (arg = args.shift)
        if arg == "--limit"
          limit = Integer(args.shift, exception: false)
          return [nil, nil, usage_error("--limit needs a positive number", "#{BIN} practices --limit 100")] unless limit&.positive?
        elsif arg.start_with?("-")
          return [nil, nil, unknown_flag(arg, "practices", FLAGS)]
        else
          paths << arg.sub(/:\d+\z/, "").delete_prefix("./").chomp("/")
        end
      end
      [paths, limit, nil]
    end

    def no_config
      @out.puts "error: #{CONFIG} not found in #{@root.sub(Dir.home, '~')}"
      @out.puts "help: copy config/rails_best_practices.yml of the kit into the application's config folder"
      1
    end

    # `--load-plugins` is never passed: it runs Ruby code from the analysed project.
    def analyse
      Tempfile.create(["kit-practices", ".json"]) do |file|
        file.close
        stdout, stderr, = @runner.call("bundle", "exec", "rails_best_practices", ".", "--silent", "--without-color",
                                       "--config", CONFIG, "--format", "json", "--output-file", file.path)
        [parse(File.read(file.path)), stdout, stderr]
      end
    end

    def parse(text)
      data = JSON.parse(text)
      data if data.is_a?(Array)
    rescue JSON::ParserError
      nil
    end

    def no_report(stdout, stderr)
      detail = cause(stdout, stderr, DETAIL_LIMIT)
      @out.puts "error: rails_best_practices did not produce a report"
      @out.puts "detail: #{quote(detail)}" unless detail.empty?
      @out.puts "help: add `gem \"rails_best_practices\", group: :development` to the Gemfile and run `bundle install`"
      1
    end

    def print_warnings(warnings, paths, limit)
      rows = warnings.map { |warning| ["#{relative(warning['filename'])}:#{warning['line_number']}", warning["message"].to_s] }
      matched = paths.empty? ? rows : rows.select { |location, _| paths.any? { |path| location.start_with?("#{path}:", "#{path}/") } }
      @passed = matched.empty?
      @out.puts summary(matched.length, rows.length, paths)
      return 0 if matched.empty?

      shown = matched.first(limit)
      @out.puts "count: #{shown.length} of #{matched.length} total" if shown.length < matched.length
      table("warnings", %w[location practice], shown)
      table("help", nil, [["Fix the code, not the config. `.claude/rules/rails-best-practices.md` says where this kit puts the code a practice names"]])
      1
    end

    def summary(matched, total, paths)
      text = "rails_best_practices: #{matched} warning#{'s' unless matched == 1}"
      paths.empty? ? text : "#{text} in #{paths.join(' ')} (#{total} in the whole application)"
    end

    def relative(filename)
      [@root, (File.realpath(@root) if File.exist?(@root))].compact.reduce(filename.to_s) { |name, root| name.delete_prefix("#{root}/") }.delete_prefix("./")
    end
  end
end
