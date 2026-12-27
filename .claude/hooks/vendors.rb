#!/usr/bin/env ruby
# frozen_string_literal: true

# Clones the repositories listed in .claude/vendors.yaml into .claude/vendors/<name> at their pinned commit,
# and prints where the kit applies each one. Ruby standard library only.
#
#   ruby .claude/hooks/vendors.rb          same as status
#   ruby .claude/hooks/vendors.rb status   show the state of each vendor, change nothing
#   ruby .claude/hooks/vendors.rb sync     clone what is missing, move to the pinned commit when it changed
#
# Output goes to stdout in a compact table form. Exit codes: 0 success, 1 error, 2 usage error.

require "yaml"
require "open3"
require "fileutils"

class Vendors
  NAME = /\A[a-z0-9][a-z0-9_-]*\z/
  SHA = /\A[0-9a-f]{40}\z/
  URL = %r{\A(https://|ssh://|git@|file://)}
  COMMANDS = %w[status sync].freeze
  HELP = <<~TEXT
    usage: ruby .claude/hooks/vendors.rb [status|sync]
      status  show the state of each vendor, change nothing (default)
      sync    clone what is missing, move to the pinned commit when it changed
  TEXT

  def initialize(root: File.expand_path("..", __dir__), out: $stdout)
    @root = root
    @out = out
    @label = File.basename(root)
  end

  def run(argv)
    return usage_error("unexpected arguments: #{argv.drop(1).join(' ')}") if argv.length > 1

    command = argv.first || "status"
    return help if %w[--help -h].include?(command)
    return usage_error("unknown command #{command}") unless COMMANDS.include?(command)

    vendors = load_manifest
    return 1 if vendors.nil?
    return empty if vendors.empty?

    rows = vendors.map { |name, spec| [name, spec["ref"][0, 7], state(name, spec, sync: command == "sync")] }
    report(rows, vendors)
  end

  private

  def help
    @out.puts HELP
    0
  end

  def usage_error(message)
    @out.puts "error: #{message}"
    @out.puts HELP
    2
  end

  def empty
    @out.puts "vendors: 0 vendors listed in #{@label}/vendors.yaml"
    0
  end

  def manifest_path
    File.join(@root, "vendors.yaml")
  end

  def dir(name)
    File.join(@root, "vendors", name)
  end

  def load_manifest
    data = YAML.safe_load_file(manifest_path) || {}
    vendors = data["vendors"] || {}
    problem = vendors.each { |name, spec| (found = invalid(name, spec)) && (break found) }
    return vendors unless problem.is_a?(String)

    manifest_error(problem)
  rescue Errno::ENOENT
    manifest_error("#{@label}/vendors.yaml not found")
  rescue Psych::Exception => e
    manifest_error("#{@label}/vendors.yaml is not valid YAML (#{e.message})")
  end

  def manifest_error(message)
    @out.puts "error: #{message}"
    @out.puts "help: fix #{@label}/vendors.yaml, then run `ruby #{@label}/hooks/vendors.rb sync`"
    nil
  end

  def invalid(name, spec)
    return "vendor name #{name.inspect} must be lowercase letters, digits, - or _" unless name.to_s.match?(NAME)
    return "#{name}: url and ref are required" unless spec.is_a?(Hash) && spec["url"] && spec["ref"]
    return "#{name}: url must start with https://, ssh:// or git@" unless spec["url"].to_s.match?(URL)
    return "#{name}: ref must be a full 40-character commit SHA, not a branch or tag" unless spec["ref"].to_s.match?(SHA)

    nil
  end

  def state(name, spec, sync:)
    path = dir(name)
    return sync ? clone(name, spec) : "missing" unless File.directory?(File.join(path, ".git"))
    return "modified" unless git(path, "status", "--porcelain").first.empty?
    return "ok" if git(path, "rev-parse", "HEAD").first == spec["ref"]

    sync ? checkout(path, spec, done: "updated") : "outdated"
  end

  def clone(name, spec)
    path = dir(name)
    FileUtils.mkdir_p(File.dirname(path))
    FileUtils.rm_rf(path)
    _, ok = git(nil, "clone", "--quiet", "--no-checkout", "--filter=blob:none", "--", spec["url"], path)
    return "failed" unless ok

    checkout(path, spec, done: "cloned")
  end

  def checkout(path, spec, done:)
    paths = Array(spec["paths"])
    steps = [%w[fetch --quiet origin]]
    steps << (paths.empty? ? %w[sparse-checkout disable] : ["sparse-checkout", "set", "--no-cone", "--", *paths])
    steps << ["checkout", "--quiet", "--detach", spec["ref"]]
    steps.all? { |step| git(path, *step).last } ? done : "failed"
  end

  def git(path, *args)
    command = ["git", *(path ? ["-C", path] : []), *args]
    out, _err, status = Open3.capture3({ "GIT_TERMINAL_PROMPT" => "0" }, *command)
    [out.strip, status.success?]
  rescue Errno::ENOENT
    ["", false]
  end

  def report(rows, vendors)
    table("vendors", %w[name ref state], rows)
    usable = rows.reject { |row| %w[missing failed].include?(row.last) }.map(&:first)
    applies = vendors.slice(*usable).flat_map do |name, spec|
      Array(spec["apply"]).map { |a| [name, a["stage"], a["when"], File.join(@label, "vendors", name, a["read"].to_s)] }
    end
    table("apply", %w[vendor stage when read], applies) unless applies.empty?
    hints(rows.map(&:last))
  end

  def hints(states)
    sync = "ruby #{@label}/hooks/vendors.rb sync"
    help = []
    help << "Run `#{sync}` to clone or update" if states.intersect?(%w[missing outdated])
    help << "Clone failed (network, url or ref); the kit works without it. Run `#{sync}` to retry" if states.include?("failed")
    help << "A vendor has local edits. Vendors are read-only: delete its folder and run `#{sync}`" if states.include?("modified")
    help << "Before work that matches a `when`, read its `read` file and apply it" if help.empty?
    table("help", nil, help.map { |line| [line] })
    states.intersect?(%w[failed modified]) ? 1 : 0
  end

  def table(name, fields, rows)
    @out.puts "#{name}[#{rows.length}]#{fields && "{#{fields.join(',')}}"}:"
    rows.each { |row| @out.puts "  #{row.map { |cell| quote(cell.to_s) }.join(',')}" }
  end

  def quote(text)
    text.match?(/[,:"\n]|\A\s|\s\z|\A\z/) ? text.inspect : text
  end
end

exit Vendors.new.run(ARGV) if $PROGRAM_NAME == __FILE__
