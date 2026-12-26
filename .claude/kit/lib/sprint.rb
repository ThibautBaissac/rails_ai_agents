# frozen_string_literal: true

module Kit
  # Reads a sprint plan, the user stories it lists and the use cases they realise, and checks that the plan can be built.
  # The order of the plan is the build order. Links are checked, never used to reorder.
  # File layouts: .claude/orchestrator/intake.md
  class Sprint
    Story = Struct.new(:id, :order, :title, :status, :points, :needs, :use_cases, :file, keyword_init: true)

    STORY_ID = /US-\d+/
    USE_CASE_ID = /UC-\d+/
    PLAN_ITEM = /\A\s*(?:\d+[.)]|[-*])\s+(?:\[[ xX]\]\s+)?(US-\d+)\b/
    TABLE_ROW = /\A\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|\s*\z/
    STORIES_DIR = "requirements/user-stories"
    USE_CASES_DIR = "requirements/use-cases"

    attr_reader :title, :plan, :stories, :problems

    # `source` is the path of a sprint plan, or a list of story ids to build in that order.
    def initialize(source, root:)
      @root = root
      @problems = []
      @found = {}
      ids = read_plan(source)
      @stories = ids.uniq.each_with_index.map { |id, index| load_story(id, index + 1) }
      check(ids)
    end

    def sound?
      @problems.empty?
    end

    def done?(story)
      story.status.to_s.casecmp?("done")
    end

    private

    def read_plan(source)
      return ids_as_plan(source) if source.all? { |item| item.match?(/\A#{STORY_ID}\z/) }

      @plan = source.first
      text = File.read(File.expand_path(@plan, @root))
      @title = text[/^#\s+(.+)$/, 1]&.strip || File.basename(@plan, ".*")
      @stories_dir = text[/^Stories:\s*(\S+)/i, 1] || STORIES_DIR
      @use_cases_dir = text[/^Use cases:\s*(\S+)/i, 1] || USE_CASES_DIR
      text.lines.filter_map { |line| line[PLAN_ITEM, 1] }
    end

    def ids_as_plan(ids)
      @title = "Stories #{ids.join(', ')}"
      @stories_dir = STORIES_DIR
      @use_cases_dir = USE_CASES_DIR
      ids
    end

    def load_story(id, order)
      files = story_files(id)
      return Story.new(id: id, order: order, title: "", status: "", points: "", needs: [], use_cases: []) if files.length != 1

      text = File.read(File.join(@root, files.first))
      fields = text.lines.filter_map { |line| line.match(TABLE_ROW)&.captures }.to_h { |name, value| [name.downcase, value] }
      Story.new(id: id, order: order, file: files.first,
                title: text[/^#\s+#{id}:?\s*(.+)$/, 1].to_s.strip,
                status: fields["status"].to_s, points: fields["story points"].to_s,
                needs: fields["dependencies"].to_s.scan(STORY_ID).uniq - [id],
                use_cases: fields["use cases"].to_s.scan(USE_CASE_ID).uniq)
    end

    def story_files(id)
      @found[id] ||= Dir.glob("**/#{id}*.md", base: File.join(@root, @stories_dir))
                        .select { |path| File.basename(path).match?(/\A#{id}(?!\d)/) }
                        .map { |path| File.join(@stories_dir, path) }.sort
    end

    def use_cases
      @use_cases ||= Dir.glob("**/*.md", base: File.join(@root, @use_cases_dir)).sort.each_with_object({}) do |path, found|
        ids = File.basename(path).scan(/\A#{USE_CASE_ID}/)
        ids += File.read(File.join(@root, @use_cases_dir, path)).scan(/^\#{1,6}\s+(#{USE_CASE_ID})\b/).flatten
        ids.each { |id| found[id] ||= File.join(@use_cases_dir, path) }
      end
    end

    def check(ids)
      problem("-", "the sprint plan lists no stories") if ids.empty?
      ids.tally.each { |id, count| problem(id, "is listed #{count} times in the sprint plan") if count > 1 }
      @stories.each do |story|
        next missing_file(story) unless story.file

        story.needs.each { |need| check_need(story, need) }
        story.use_cases.each do |id|
          problem(story.id, "realises #{id}, which has no use case under #{@use_cases_dir}") unless use_cases.key?(id)
        end
      end
      circles.each { |circle| problem(circle.first, "circle of stories that need each other: #{circle.join(' -> ')}") }
    end

    def missing_file(story)
      count = story_files(story.id).length
      problem(story.id, count.zero? ? "has no story file under #{@stories_dir}" : "has #{count} story files: #{story_files(story.id).join(' ')}")
    end

    def check_need(story, need)
      needed = @stories.find { |other| other.id == need }
      if needed
        problem(story.id, "is placed before #{need}, which it needs") if needed.order > story.order
      elsif story_files(need).empty?
        problem(story.id, "needs #{need}, which has no story file under #{@stories_dir}")
      elsif !done?(outside(need))
        problem(story.id, "needs #{need}, which is not in this sprint and not Done")
      end
    end

    # A story that is needed but not part of the plan.
    def outside(id)
      @outside ||= {}
      @outside[id] ||= load_story(id, nil)
    end

    def needs_of(id)
      story = @stories.find { |other| other.id == id }
      story ||= outside(id) unless story_files(id).empty?
      story ? story.needs : []
    end

    # Each circle once, as the path that closes it.
    def circles
      found = []
      state = {}
      walk = lambda do |id, path|
        next found << (path[path.index(id)..] + [id]) if state[id] == :open
        next if state[id]

        state[id] = :open
        needs_of(id).each { |need| walk.call(need, path + [id]) }
        state[id] = :closed
      end
      @stories.each { |story| walk.call(story.id, []) }
      found
    end

    def problem(story, text)
      @problems << [story, text]
    end
  end
end
