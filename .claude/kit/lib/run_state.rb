# frozen_string_literal: true

require "json"
require "fileutils"
require "time"

module Kit
  # The state of one sprint run, kept in .specify/orchestrator/run.json. Format: .claude/orchestrator/contracts.md
  class RunState
    PATH = ".specify/orchestrator/run.json"
    ROUTING = File.expand_path("../../orchestrator/routing.md", __dir__)
    STORY_STATES = %w[waiting set_aside building done failed blocked].freeze
    FINAL = %w[done failed blocked].freeze
    ATTEMPTS = 2
    TASK_LINE = /\A- \[([ xX])\]\s+(T\d+)\s+(.*)\z/
    FILE_PATH = %r{(?:[\w.-]+/)+[\w.*-]*\w}
    FALLBACK_AGENT = "general-purpose"

    attr_reader :data

    def self.load(root)
      path = File.join(root, PATH)
      new(root, JSON.parse(File.read(path))) if File.exist?(path)
    end

    def self.start(root, sprint)
      stories = sprint.stories.map do |story|
        { "id" => story.id, "order" => story.order, "title" => story.title, "file" => story.file,
          "status" => sprint.done?(story) ? "done" : "waiting", "needs" => story.needs, "use_cases" => story.use_cases,
          "feature" => nil, "note" => nil, "tasks" => [] }
      end
      new(root, { "version" => 1, "sprint" => sprint.title, "plan" => sprint.plan, "started" => Time.now.utc.iso8601, "stories" => stories })
    end

    def initialize(root, data)
      @root = root
      @data = data
    end

    def stories
      @data["stories"]
    end

    def story(id)
      stories.find { |story| story["id"] == id }
    end

    def task(story, id)
      story["tasks"].find { |task| task["id"] == id }
    end

    # The story to work on now: the one being built, else the first in sprint order whose needed stories are done.
    def next_story
      stories.find { |story| story["status"] == "building" } ||
        stories.find { |story| story["status"] == "waiting" && needs(story).all? { |need| need["status"] == "done" } }
    end

    def waits_on_set_aside?(story)
      story["status"] == "waiting" && needs(story).any? { |need| need["status"] == "set_aside" || waits_on_set_aside?(need) }
    end

    # Needed stories that are part of this sprint. The others were Done when the run started.
    def needs(story)
      story["needs"].filter_map { |id| story(id) }
    end

    # A story that needs a failed or blocked story is blocked. Returns the ids newly blocked.
    def settle
      blocked = []
      stories.each do |story|
        next unless story["status"] == "waiting" && needs(story).any? { |need| %w[failed blocked].include?(need["status"]) }

        story["status"] = "blocked"
        story["note"] = "needs #{needs(story).select { |need| %w[failed blocked].include?(need['status']) }.map { |need| need['id'] }.join(' ')}"
        blocked << story["id"]
      end
      blocked
    end

    # Reads the tasks of a story from its tasks.md. Tasks already known keep their state.
    def read_tasks(story, path)
      phase = ""
      known = story["tasks"].to_h { |task| [task["id"], task] }
      story["tasks"] = File.readlines(File.expand_path(path, @root), chomp: true).filter_map do |line|
        phase = line.sub(/\A##\s+/, "") if line.start_with?("## ")
        box, id, rest = line.match(TASK_LINE)&.captures
        next unless id

        known[id] || new_task(id, phase, rest, done: box != " ")
      end
    end

    def save
      path = File.join(@root, PATH)
      FileUtils.mkdir_p(File.dirname(path))
      File.write("#{path}.tmp", "#{JSON.pretty_generate(@data)}\n")
      File.rename("#{path}.tmp", path)
    end

    # Moves the finished or abandoned run aside so a new one can start.
    def self.archive(root)
      path = File.join(root, PATH)
      target = path.sub(/\.json\z/, "-#{Time.now.utc.strftime('%Y%m%d%H%M%S')}.json")
      File.rename(path, target)
      target.delete_prefix("#{root}/")
    end

    private

    def new_task(id, phase, rest, done:)
      text = rest.gsub(/\[(P|US\d+)\]\s*/, "").delete("`").strip
      files = text.scan(FILE_PATH).uniq
      { "id" => id, "phase" => phase, "parallel" => rest.include?("[P]"), "description" => text, "files" => files,
        "agent" => agent_for(files, text), "status" => done ? "done" : "pending", "attempts" => 0, "gate" => done ? "ticked in tasks.md" : nil }
    end

    # First matching row of the routing table wins. A row is a path pattern, or `word: text` matched against the task text.
    def agent_for(files, text)
      routes.each do |target, agent|
        word = target[/\Aword:\s*(.+)\z/, 1]
        return agent if word ? text.match?(/\b#{Regexp.escape(word)}/i) : files.any? { |file| File.fnmatch?(target, file, File::FNM_PATHNAME | File::FNM_EXTGLOB) }
      end
      FALLBACK_AGENT
    end

    def routes
      @routes ||= File.readlines(ROUTING, chomp: true).filter_map do |line|
        cells = line.split("|").map { |cell| cell.delete("`").strip }
        cells[1, 2] if cells.length >= 3 && cells[2].match?(/\A[a-z-]+\z/) && cells[1] != "Task target"
      end
    end
  end
end
