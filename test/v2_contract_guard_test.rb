# frozen_string_literal: true

require_relative "test_helper"

# Temporary. Group 20-I (#284) removes this file when `integration/v2.0` goes
# to `main`.
#
# A sync from `main` merges 1.x code into the 2.0 branch. These tests fail
# such a merge when it brings back a 1.x exit code, the 1.x "becomes an
# error" phrase, or a 1.x schema version.
class V2ContractGuardTest < Minitest::Test
  # Each 1.x run rescue ended with a bare `exit 1`. In 2.0 a run failure exits
  # 3, and only the gate line (`exit [..].max`) and `migrate`
  # (`exit(... ? 0 : 1)`) can exit 1. This finds a bare `exit 1` statement. It
  # does not find `exit 1 if ...` or `exit(code)`.
  def test_cli_has_no_bare_exit_one_statement
    lines = File.readlines(File.expand_path("../lib/mutineer/cli.rb", __dir__))
    bare = lines.each_with_index.select { |line, _| line.match?(/^\s*exit\(?\s*1\)?\s*(?:#.*)?$/) }
    assert_empty bare.map { |line, i| "cli.rb:#{i + 1}: #{line.strip}" },
                 "a run failure exits 3 in 2.0, not 1"
  end

  # 1.x warnings said "this becomes an error in Mutineer 2.0", and the
  # --rails notice said "in Mutineer 2.0, --rails uses --daemon". In 2.0 each
  # of those is done or gone, so neither phrase nor the constant may come back
  # with a sync.
  def test_the_2_0_phrase_is_gone
    root = File.expand_path("..", __dir__)
    files = Dir[File.join(root, "lib/**/*.rb")] + [File.join(root, "action.yml")]
    hits = files.select do |path|
      text = File.read(path)
      text.match?(/becomes an error in mutineer 2\.0/i) || text.include?("BECOMES_ERROR_IN_2_0") ||
        (path.include?("/lib/") && (text.match?(/2\.0 will/i) || text.match?(/in Mutineer 2\.0/i)))
    end
    assert_empty hits.map { |path| path.delete_prefix("#{root}/") }
  end

  # The in-process fallback must never start while another run holds the
  # lock (20-D2 KTD4). The lock is typed (RailsWorkerDb::RunLocked) only when
  # each lock site raises through run_locked!, so the text has one source. A
  # new lock site that raises the plain text fails here.
  def test_the_lock_message_has_one_source
    text = File.read(File.expand_path("../lib/mutineer/rails_worker_db.rb", __dir__))
    assert_equal 1, text.scan("another Mutineer run is using").size
    assert_match(/def self\.run_locked!\(base\) = raise\(RunLocked, "another Mutineer run is using/, text)
  end

  def test_schema_version_is_major_two
    assert_match(/\A2\./, Mutineer::Reporter::SCHEMA_VERSION)
  end
end
