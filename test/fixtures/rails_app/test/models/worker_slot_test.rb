# frozen_string_literal: true

require "test_helper"

# Each worker must see only its own rows (#337). The test tags a table with
# the name of the database it runs on and commits the row (no transaction),
# so a later fork of another worker on the same database fails, and the
# WorkerSlot mutant it ran reads as killed. With MUTINEER_SLOT_LOG set, a
# mutant fork also logs its worker daemon's pid and that name, one file per process.
class WorkerSlotTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "each worker keeps its own rows" do
    conn = ActiveRecord::Base.connection
    name = own_database(conn)
    # A coverage fork (Coverage running: the map build and the clean check)
    # also routes to slot 0, so only a mutant fork logs its database.
    if (dir = ENV["MUTINEER_SLOT_LOG"]) && !(defined?(Coverage) && Coverage.running?)
      # The parent is the worker daemon, so the test can map each worker to its database.
      File.open(File.join(dir, "slot-#{Process.pid}"), "a") { |f| f.puts("#{Process.ppid} #{name}") }
    end
    conn.execute("CREATE TABLE IF NOT EXISTS worker_marks (tag VARCHAR(255))")
    # The base database's own rows come into a SQLite copy: the clean check
    # runs there before the copy is made.
    others = conn.select_values("SELECT tag FROM worker_marks").uniq - [name, base_database(conn)]
    assert_empty others, "rows of another worker's database"
    conn.execute("INSERT INTO worker_marks (tag) VALUES (#{conn.quote(name)})")
    sleep 0.3 # so both workers take mutants

    assert_equal 6, WorkerSlot.pad(6)
    assert_equal 6, WorkerSlot.trim(6)
    assert_equal 6, WorkerSlot.keep(6)
    assert_equal 6, WorkerSlot.split(6)
    assert_equal 6, WorkerSlot.lift(6)
    assert_equal 6, WorkerSlot.drop(6)
  end

  private

  def own_database(conn)
    case conn.adapter_name
    when /sqlite/i then conn.select_value("SELECT file FROM pragma_database_list WHERE name = 'main'")
    when /postg/i then conn.select_value("SELECT current_database()")
    else conn.select_value("SELECT DATABASE()")
    end
  end

  # The base database, from the environment that config/database.yml reads.
  # In a worker, ActiveRecord::Base.configurations names the worker's copy
  # for the primary (#621), so the name cannot come from there.
  def base_database(conn)
    return Rails.root.join("storage/test.sqlite3").to_s if conn.adapter_name.match?(/sqlite/i)

    ENV.fetch(conn.adapter_name.match?(/postg/i) ? "PGDATABASE" : "MYSQL_DATABASE", "mutineer_rails_test")
  end
end
