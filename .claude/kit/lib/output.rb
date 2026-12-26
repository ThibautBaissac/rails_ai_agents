# frozen_string_literal: true

module Kit
  VERSION = "0.1.0"
  BIN = ".claude/kit/kit"

  # Shared output and argument helpers. Tables follow the TOON layout: `name[count]{fields}:` then one row per line.
  module Output
    def table(name, fields, rows)
      @out.puts "#{name}[#{rows.length}]#{fields && "{#{fields.join(',')}}"}:"
      rows.each { |row| @out.puts "  #{row.map { |cell| quote(cell.to_s) }.join(',')}" }
    end

    def quote(text)
      text.match?(/[,:"\n]|\A\s|\s\z|\A\z/) ? text.inspect : text
    end

    # One line, without terminal colour codes.
    def flatten(text)
      text.to_s.gsub(/\e\[[0-9;]*m/, "").split.join(" ")
    end

    # The first `limit` characters, with the total size when something was cut.
    def head(text, limit)
      text.length > limit ? "#{text[0, limit]}... (truncated, #{text.length} chars total)" : text
    end

    # Why a command failed: its error output without the backtrace lines, on one line.
    def cause(stdout, stderr, limit)
      text = stderr.to_s.strip.empty? ? stdout.to_s : stderr.to_s
      head(flatten(text.lines.grep_v(/\A\s+from /).join), limit)
    end

    def usage(help)
      @out.puts help
      0
    end

    def usage_error(message, help)
      @out.puts "error: #{message}"
      @out.puts "help: #{help}"
      2
    end

    def unknown_flag(flag, command, valid)
      usage_error("unknown flag #{flag} for `#{command}`", "valid flags for `#{command}`: #{valid.join(', ')}, --help")
    end
  end
end
