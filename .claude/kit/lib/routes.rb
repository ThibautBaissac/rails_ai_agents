# frozen_string_literal: true

module Kit
  # Lists the application's routes as verb, path, action and helper name, filtered by text.
  class Routes
    include Output

    FLAGS = %w[--limit].freeze
    LIMIT = 100
    DETAIL_LIMIT = 600
    FIELD = /\A(Prefix|Verb|URI|Controller#Action)\s*\|\s?(.*)$/
    HELP = <<~TEXT
      usage: #{BIN} routes [text ...] [--limit N]
        text       show only routes whose verb, path, action or helper contains every text (case ignored)
        --limit N  most routes to print (default: #{LIMIT})
      output: verb, path, action (controller#action), helper (add _path or _url)
      examples:
        #{BIN} routes users
        #{BIN} routes orders post
        #{BIN} routes --limit 300
    TEXT

    def initialize(out:, runner:, root:)
      @out = out
      @runner = runner
      @root = root
    end

    def run(args)
      return usage(HELP) if args.include?("--help")

      terms, limit, error = parse_args(args)
      return error if error
      return not_rails unless File.exist?(File.join(@root, "bin", "rails"))

      stdout, stderr, success = @runner.call("bin/rails", "routes", "--expanded")
      return load_failure(stdout, stderr) unless success

      print_routes(parse(stdout), terms, limit)
    end

    private

    def parse_args(args)
      terms = []
      limit = LIMIT
      args = args.dup
      while (arg = args.shift)
        if arg == "--limit"
          limit = Integer(args.shift, exception: false)
          return [nil, nil, usage_error("--limit needs a positive number", "#{BIN} routes --limit 300")] unless limit&.positive?
        elsif arg.start_with?("-")
          return [nil, nil, unknown_flag(arg, "routes", FLAGS)]
        else
          terms << arg.downcase
        end
      end
      [terms, limit, nil]
    end

    def not_rails
      @out.puts "error: bin/rails not found in #{@root.sub(Dir.home, '~')}"
      @out.puts "help: run this from the root of the Rails application"
      1
    end

    def load_failure(stdout, stderr)
      detail = cause(stdout, stderr, DETAIL_LIMIT)
      @out.puts "error: the application did not load its routes"
      @out.puts "detail: #{quote(detail)}" unless detail.empty?
      @out.puts "help: fix the error above; `bin/rails routes` shows the raw output"
      1
    end

    # Reads the output of `bin/rails routes --expanded`: one block per route, one `Name | value` line per field.
    def parse(text)
      blocks = []
      text.each_line do |line|
        next blocks << {} if line.start_with?("--[ Route")

        match = line.match(FIELD)
        blocks.last[match[1]] = match[2].strip if match && blocks.last
      end
      named = {}
      blocks.map do |block|
        path = block["URI"].to_s.sub("(.:format)", "")
        # Rails prints the helper name only on the first route of a path; the other verbs share it.
        helper = named[path] ||= block["Prefix"].to_s
        [block["Verb"].to_s.empty? ? "ANY" : block["Verb"], path, block["Controller#Action"].to_s, helper]
      end
    end

    def print_routes(routes, terms, limit)
      return (@out.puts "routes: 0 routes defined in this application") || 0 if routes.empty?

      matched = routes.select { |route| terms.all? { |term| route.join(" ").downcase.include?(term) } }
      return (@out.puts "routes: 0 of #{routes.length} routes match #{terms.join(' ').inspect}") || 0 if matched.empty?

      shown = matched.first(limit)
      @out.puts "count: #{shown.length} of #{routes.length} total"
      table("routes", %w[verb path action helper], shown)
      more(matched.length, terms) if shown.length < matched.length
      0
    end

    def more(matched, terms)
      command = ["#{BIN} routes", *terms, "--limit #{matched}"].join(" ")
      table("help", nil, [["#{matched} routes match. Add a filter text to narrow, or run `#{command}` for all of them"]])
    end
  end
end
