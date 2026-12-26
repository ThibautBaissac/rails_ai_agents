# frozen_string_literal: true

# Run with: ruby .claude/kit/test/kit_test.rb

require "minitest/autorun"
require "json"
require "stringio"
require "tmpdir"
require_relative "../lib/cli"

class KitTest < Minitest::Test
  ROUTES = <<~TEXT
    --[ Route 1 ]--------------------------------------------------
    Prefix            | users
    Verb              | GET
    URI               | /users(.:format)
    Controller#Action | users#index
    Source Location   | config/routes.rb:2
    --[ Route 2 ]--------------------------------------------------
    Prefix            |
    Verb              | POST
    URI               | /users(.:format)
    Controller#Action | users#create
    --[ Route 3 ]--------------------------------------------------
    Prefix            | user
    Verb              | GET
    URI               | /users/:id(.:format)
    Controller#Action | users#show
    --[ Route 4 ]--------------------------------------------------
    Prefix            |
    Verb              | DELETE
    URI               | /users/:id(.:format)
    Controller#Action | users#destroy
    --[ Route 5 ]--------------------------------------------------
    Prefix            | orders
    Verb              | GET
    URI               | /orders(.:format)
    Controller#Action | orders#index
  TEXT

  def setup
    @dir = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(@dir, "bin"))
    File.write(File.join(@dir, "bin", "rails"), "")
    @commands = []
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  # Runs the CLI with a fake command runner. `rspec` is the parsed JSON report rspec would write to --out.
  def kit(*argv, rspec: nil, stdout: "", stderr: "", success: true)
    out = StringIO.new
    runner = lambda do |*command|
      @commands << command
      target = command[command.index("--out") + 1] if command.include?("--out")
      File.write(target, JSON.generate(rspec)) if target && rspec
      [stdout, stderr, success]
    end
    code = Kit::CLI.new(out: out, runner: runner, root: @dir).run(argv)
    [out.string, code]
  end

  def report(examples: [], messages: nil, errors: 0)
    failed = examples.count { |e| e["status"] == "failed" }
    pending = examples.count { |e| e["status"] == "pending" }
    { "examples" => examples, "messages" => messages,
      "summary" => { "duration" => 1.234, "example_count" => examples.length, "failure_count" => failed,
                     "pending_count" => pending, "errors_outside_of_examples_count" => errors } }.compact
  end

  def example(status, line: 25, message: "expected true\n     got false", backtrace: nil)
    base = { "full_description" => "User validates email", "status" => status,
             "file_path" => "./spec/models/user_spec.rb", "line_number" => line }
    return base unless status == "failed"

    base.merge("exception" => { "class" => "RSpec::Expectations::ExpectationNotMetError", "message" => message,
                                "backtrace" => backtrace || ["/gems/rspec-core/lib/runner.rb:1", "./spec/models/user_spec.rb:27"] })
  end

  # --- top level ---

  def test_home_identifies_the_tool_and_lists_commands
    out, code = kit
    assert_equal 0, code
    assert_match(/^bin: .*kit$/, out)
    assert_match(/^description: /, out)
    assert_includes out, "commands[6]{command,does}:"
  end

  def test_unknown_command_is_a_usage_error
    out, code = kit("spec")
    assert_equal 2, code
    assert_includes out, "error: unknown command spec"
    assert_includes out, "specs"
  end

  def test_version
    out, code = kit("--version")
    assert_equal 0, code
    assert_match(/\A\d+\.\d+\.\d+\n\z/, out)
  end

  # --- specs ---

  def test_specs_passing_run_is_one_line
    out, code = kit("specs", rspec: report(examples: [example("passed"), example("passed")]))
    assert_equal 0, code
    assert_equal "rspec: 2 examples, 0 failed, 0 pending (1.23s)\n", out
    assert_equal "rspec: 1 example, 0 failed, 0 pending (1.23s)\n", kit("specs", rspec: report(examples: [example("passed")])).first
  end

  def test_specs_passes_paths_and_asks_for_json
    kit("specs", "spec/models", "--fail-fast", rspec: report(examples: [example("passed")]))
    command = @commands.first
    assert_equal %w[bundle exec rspec spec/models --fail-fast], command.first(5)
    assert_includes command, "json"
  end

  def test_specs_failure_lists_location_example_and_error
    out, code = kit("specs", rspec: report(examples: [example("passed"), example("failed"), example("pending")]))
    assert_equal 1, code
    assert_includes out, "rspec: 3 examples, 1 failed, 1 pending (1.23s)"
    assert_includes out, "failures[1]{location,example,error}:"
    assert_includes out, "  \"spec/models/user_spec.rb:25\",User validates email,expected true got false"
    assert_includes out, "specs spec/models/user_spec.rb:25 --full"
    refute_includes out, "runner.rb"
  end

  def test_specs_truncates_long_errors_and_says_so
    out, = kit("specs", rspec: report(examples: [example("failed", message: "x" * 900)]))
    assert_includes out, "... (truncated, 900 chars total)"
    refute_includes out, "x" * 400
  end

  def test_specs_full_shows_whole_message_and_application_backtrace
    out, code = kit("specs", "--full", rspec: report(examples: [example("failed", message: "x" * 900)]))
    assert_equal 1, code
    assert_includes out, "x" * 900
    assert_includes out, "./spec/models/user_spec.rb:27"
    refute_includes out, "/gems/rspec-core"
    refute_includes out, "truncated"
  end

  def test_specs_zero_examples_is_stated
    out, code = kit("specs", "spec/nothing", rspec: report)
    assert_equal 0, code
    assert_includes out, "rspec: 0 examples found in spec/nothing"
  end

  def test_specs_error_outside_examples_fails_with_the_message
    out, code = kit("specs", rspec: report(messages: ["An error occurred while loading ./spec/a_spec.rb.\nNameError: boom\n# /gems/rspec-core/lib/x.rb:1", "No examples found."], errors: 1))
    assert_equal 1, code
    assert_includes out, "1 error outside examples"
    assert_includes out, "errors[1]:"
    refute_includes out, "/gems/rspec-core"
    assert_includes out, "NameError: boom"
  end

  def test_specs_that_cannot_start_reports_a_structured_error
    out, code = kit("specs", stderr: "Could not locate Gemfile", success: false)
    assert_equal 1, code
    assert_includes out, "error: rspec did not produce a report"
    assert_includes out, "Could not locate Gemfile"
    assert_includes out, "help: "
  end

  def test_specs_rejects_unknown_flags_and_lists_valid_ones
    out, code = kit("specs", "--ful")
    assert_equal 2, code
    assert_includes out, "error: unknown flag --ful for `specs`"
    assert_includes out, "--full"
    assert_empty @commands
  end

  # --- routes ---

  def test_routes_lists_four_fields_with_total_and_inherited_helper
    out, code = kit("routes", stdout: ROUTES)
    assert_equal 0, code
    assert_includes out, "count: 5 of 5 total"
    assert_includes out, "routes[5]{verb,path,action,helper}:"
    assert_includes out, "  GET,/users,users#index,users"
    assert_includes out, "  POST,/users,users#create,users"
    assert_includes out, %(  DELETE,"/users/:id",users#destroy,user)
    refute_includes out, "(.:format)"
  end

  def test_routes_filter_matches_any_field
    out, = kit("routes", "orders", stdout: ROUTES)
    assert_includes out, "count: 1 of 5 total"
    assert_includes out, "  GET,/orders,orders#index,orders"
    refute_includes out, "users#index"
  end

  def test_routes_filter_terms_must_all_match
    out, = kit("routes", "users", "delete", stdout: ROUTES)
    assert_includes out, "count: 1 of 5 total"
    assert_includes out, "users#destroy"
  end

  def test_routes_no_match_is_stated
    out, code = kit("routes", "invoices", stdout: ROUTES)
    assert_equal 0, code
    assert_equal "routes: 0 of 5 routes match \"invoices\"\n", out
  end

  def test_routes_limit_says_how_to_see_the_rest
    out, = kit("routes", "--limit", "2", stdout: ROUTES)
    assert_includes out, "count: 2 of 5 total"
    assert_includes out, "routes[2]{verb,path,action,helper}:"
    assert_includes out, "--limit 5"
  end

  def test_routes_limit_needs_a_positive_number
    out, code = kit("routes", "--limit", "many")
    assert_equal 2, code
    assert_includes out, "error: --limit needs a positive number"
  end

  def test_routes_outside_a_rails_app
    FileUtils.rm_rf(File.join(@dir, "bin"))
    out, code = kit("routes")
    assert_equal 1, code
    assert_includes out, "error: bin/rails not found"
    assert_empty @commands
  end

  def test_routes_boot_failure_reports_the_cause
    out, code = kit("routes", stderr: "config/routes.rb:3:in 'x': uninitialized constant Foo (NameError)\n#{"\tfrom /gems/railties/lib/rails.rb:1\n" * 300}", success: false)
    assert_equal 1, code
    assert_includes out, "error: the application did not load its routes"
    assert_includes out, "uninitialized constant Foo"
    refute_includes out, "/gems/railties"
  end

  def test_routes_rejects_unknown_flags
    out, code = kit("routes", "--grep", "users")
    assert_equal 2, code
    assert_includes out, "error: unknown flag --grep for `routes`"
    assert_includes out, "--limit"
  end

  def test_subcommand_help
    out, code = kit("routes", "--help")
    assert_equal 0, code
    assert_includes out, "usage: "
    assert_includes out, "--limit"
  end
end
