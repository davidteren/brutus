# frozen_string_literal: true

require_relative "test_helper"
require "mutineer/config"
require "mutineer/daemon_client"
require "mutineer/rails_worker_db"
require "mutineer/runner"
require "open3"
require "tmpdir"

# The database isolation contract for parallel daemon workers (#337), on the
# fixture app's layouts: worker identity and row isolation, an inline pool at
# boot and in a test, and a second database on a server. Active Record pools
# only: a raw driver connection is not covered (#616). Runs on SQLite here, and
# on PostgreSQL and MySQL in the CI jobs that set DB. The source is app/models/worker_slot.rb, whose every
# mutant is equivalent: a kill there means two workers shared a database.
class DaemonIsolationTest < Minitest::Test
  APP = File.expand_path("fixtures/rails_app", __dir__)
  SLOT = File.join(APP, "app/models/worker_slot.rb")
  SLOT_TEST = File.join(APP, "test/models/worker_slot_test.rb")
  INLINE_TEST = File.join(APP, "test/models/inline_use_test.rb")
  APP_RECORD = File.join(APP, "app/models/application_record.rb")
  APP_RECORD_TEST = File.join(APP, "test/models/application_record_test.rb")
  SLOT1 = File.join(APP, "storage", "test-1.sqlite3")
  ENV_KEYS = %w[MUTINEER_INLINE_POOL MUTINEER_EAGER_LOAD MUTINEER_TOPOLOGY MUTINEER_SLOT_LOG MUTINEER_CONNECTS_TO].freeze
  # The layouts with a server database (DB=postgres or DB=mysql).
  LAYOUTS = %w[sqlite+server server+sqlite server+server server+sqlite+sqlite].freeze

  def setup
    @saved_env = ENV_KEYS.to_h { |key| [key, ENV.fetch(key, nil)] }
  end

  def teardown
    @saved_env.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  # AE4: at --jobs 2 each worker uses its own database, no fork sees a row
  # of the other worker, and each mutant id has the status of --jobs 1.
  def test_each_worker_uses_its_own_database
    serial_logged, serial = with_slot_log { run_app(1) }
    logged, parallel = with_slot_log { run_app(2) }

    assert_equal statuses(serial), statuses(parallel)
    assert_equal 0, parallel.errored_count
    assert_equal 0, parallel.killed_count, "a kill means two workers shared a database"
    assert_equal [[worker_databases.first]], by_worker(serial_logged).values
    by_daemon = by_worker(logged)
    assert_equal 2, by_daemon.size, "both worker daemons ran mutants"
    assert by_daemon.values.all? { |names| names.size == 1 }, "each worker uses one database: #{by_daemon}"
    assert_equal worker_databases.sort, by_daemon.values.flatten.sort, "the two workers use slot 0 and slot 1"
  end

  # #621: a connects_to in the primary class, first loaded by a test, keeps
  # each fork on its worker database, with one worker and with two. On SQLite
  # the route is route_sqlite_configs (#332), so these two tests guard against
  # a regression there; the PostgreSQL and MySQL jobs exercise RailsWorkerDb.connect.
  def test_a_lazy_connects_to_in_the_primary_class_keeps_each_worker_database
    ENV.delete("MUTINEER_EAGER_LOAD")
    (sqlite_primary? ? %w[writing replica] : %w[writing]).each do |kind|
      ENV["MUTINEER_CONNECTS_TO"] = kind
      serial_logged, serial = with_slot_log { run_app(1) }
      logged, parallel = with_slot_log { run_app(2) }

      assert_equal 0, parallel.errored_count, kind
      assert_equal 0, parallel.killed_count, "#{kind}: a kill means two workers shared a database"
      assert_equal statuses(serial), statuses(parallel), kind
      assert_equal [[worker_databases.first]], by_worker(serial_logged).values,
                   "#{kind}: one worker uses slot 0, not the base database"
      by_daemon = by_worker(logged)
      assert_equal 2, by_daemon.size, "#{kind}: both worker daemons ran mutants"
      assert by_daemon.values.all? { |names| names.size == 1 }, "#{kind}: each worker uses one database: #{by_daemon}"
      assert_equal worker_databases.sort, by_daemon.values.flatten.sort, "#{kind}: the two workers use slot 0 and slot 1"
    end
  end

  # #621: a mutant of the file that holds the connects_to reloads the class
  # body in the fork, after the route. A parallel fork scores error when a
  # used pool is not on its own database, so 0 errors proves the route held.
  def test_a_mutant_of_the_file_with_the_connects_to_gets_a_verdict_in_parallel
    ENV["MUTINEER_CONNECTS_TO"] = "writing"
    [nil, "1"].each do |eager|
      eager ? ENV["MUTINEER_EAGER_LOAD"] = eager : ENV.delete("MUTINEER_EAGER_LOAD")
      serial = run_app(1, sources: [APP_RECORD], tests: [APP_RECORD_TEST])
      parallel = run_app(2, sources: [APP_RECORD], tests: [APP_RECORD_TEST])

      assert_operator parallel.results.size, :>=, 2, "one mutant runs one worker, and one worker runs no check"
      assert_equal 0, parallel.errored_count, "eager load #{eager.inspect}"
      assert_equal parallel.results.size, parallel.killed_count
      assert_equal statuses(serial), statuses(parallel)
    end
  end

  # AE1: a pool from an inline hash, registered when the app has booted,
  # gives one worker and one warning before any mutant runs. On a SQLite
  # primary the run refuses the inline SQLite pool instead (AE8, #332).
  def test_a_boot_time_inline_pool_runs_one_worker
    ENV["MUTINEER_INLINE_POOL"] = "boot"
    return assert_refused_before_any_mutant if sqlite_primary?

    serial = run_app(1)
    parallel = nil
    _out, err = capture_subprocess_io { parallel = run_app(2, quiet: false) }

    assert_equal 1, err.scan("Mutineer runs one worker").size, err
    assert_includes err, "InlineRecord ("
    assert_equal statuses(serial), statuses(parallel)
  end

  # AE2: the same pool, first used in a test of a parallel run, scores each
  # mutant error, and the cause names the pool and the way out.
  def test_an_inline_pool_opened_in_a_test_errors_each_parallel_mutant
    ENV["MUTINEER_INLINE_POOL"] = "lazy"
    parallel = run_app(2, tests: [INLINE_TEST])

    assert_each_errors(parallel, sqlite_primary? ? "config/database.yml" : "--jobs 1")
  end

  # AE2: with one worker there is no other worker, so no #337 check and no error.
  # On a SQLite primary the routing check of #332 still runs (C9), so each
  # mutant scores error at one worker too.
  def test_an_inline_pool_opened_in_a_test_with_one_worker
    ENV["MUTINEER_INLINE_POOL"] = "lazy"
    serial = run_app(1, tests: [INLINE_TEST])
    return assert_each_errors(serial, "config/database.yml") if sqlite_primary?

    assert_equal 0, serial.errored_count
    assert_equal serial.results.size, serial.survived_count
  end

  # D12: with eager load the lazy class is loaded at boot, so the same app
  # gets the result of AE1 instead of AE2.
  def test_an_eager_loaded_inline_pool_runs_one_worker
    ENV["MUTINEER_INLINE_POOL"] = "lazy"
    ENV["MUTINEER_EAGER_LOAD"] = "1"
    return assert_refused_before_any_mutant(tests: [INLINE_TEST]) if sqlite_primary?

    serial = run_app(1, tests: [INLINE_TEST])
    parallel = nil
    _out, err = capture_subprocess_io { parallel = run_app(2, tests: [INLINE_TEST], quiet: false) }

    assert_equal 1, err.scan("Mutineer runs one worker").size, err
    assert_equal 0, parallel.errored_count
    assert_equal statuses(serial), statuses(parallel)
  end

  # AE5: a second database on each layout with a server gives one worker.
  # The test pins only "Mutineer runs one worker", because #335 changes the
  # rest of the sentence.
  def test_a_second_database_runs_one_worker_on_each_layout
    skip_unless_server
    LAYOUTS.each do |layout|
      ENV["MUTINEER_TOPOLOGY"] = layout
      create_extra_database if layout.split("+").drop(1).include?("server")
      serial = run_app(1)
      parallel = nil
      err = nil
      logged, = with_slot_log do
        _out, err = capture_subprocess_io { parallel = run_app(2, quiet: false) }
      end

      assert_equal 1, err.scan("Mutineer runs one worker").size, "#{layout}: #{err}"
      assert_equal [[worker_databases.first]], by_worker(logged).values, layout
      assert_equal statuses(serial), statuses(parallel), layout
    end
  end

  # AE5: with the other databases in shared_databases, each layout runs two
  # workers, each on its own copy of the primary, with no error.
  def test_shared_second_databases_run_two_workers_on_each_layout
    skip_unless_server
    LAYOUTS.each do |layout|
      ENV["MUTINEER_TOPOLOGY"] = layout
      create_extra_database if layout.split("+").drop(1).include?("server")
      shared = %w[extra extra2].first(layout.count("+"))
      serial = run_app(1, shared_databases: shared)
      parallel = nil
      err = nil
      logged, = with_slot_log do
        _out, err = capture_subprocess_io { parallel = run_app(2, shared_databases: shared, quiet: false) }
      end

      refute_includes err, "Mutineer runs one worker", layout
      assert_equal 0, parallel.errored_count, layout
      assert_equal worker_databases.sort, by_worker(logged).values.flatten.sort, layout
      assert_equal statuses(serial), statuses(parallel), layout
    end
  end

  private

  # AE8 (#332): on a SQLite primary an inline SQLite pool registered at boot
  # stops the run before any mutant, with no one-worker warning first.
  def assert_refused_before_any_mutant(tests: [SLOT_TEST])
    File.delete(SLOT1) if File.exist?(SLOT1)
    error = nil
    _out, err = capture_subprocess_io do
      error = assert_raises(Mutineer::DaemonBootError) { run_app(2, tests: tests, quiet: false) }
    end
    assert_includes error.message, "InlineRecord uses an inline SQLite database"
    assert_includes error.message, "config/database.yml"
    refute_includes err, "Mutineer runs one worker"
    refute File.exist?(SLOT1), "no worker copy is made"
  end

  # Every mutant scores error, and each cause names the pool and `hint`.
  def assert_each_errors(aggregate, hint)
    refute_empty aggregate.results
    aggregate.results.each do |result|
      assert_equal :error, result.status, result.id
      assert_includes result.details.to_s, "InlineRecord"
      assert_includes result.details.to_s, hint
    end
  end

  def run_app(jobs, sources: [SLOT], tests: [SLOT_TEST], shared_databases: [], quiet: true)
    config = Mutineer::Config.new(
      sources: sources, tests: tests, project_root: APP, boot: "config/environment",
      rails: true, daemon: true, strategy: "reload", framework: "minitest", jobs: jobs,
      shared_databases: shared_databases
    )
    return Mutineer::Runner.execute(config).first unless quiet

    aggregate = nil
    capture_subprocess_io { aggregate = Mutineer::Runner.execute(config).first }
    aggregate
  end

  # Runs the block with MUTINEER_SLOT_LOG set, and returns the database
  # names the mutant forks logged, with the block's value.
  def with_slot_log
    Dir.mktmpdir("mutineer-slots") do |dir|
      ENV["MUTINEER_SLOT_LOG"] = dir
      value = yield
      names = Dir[File.join(dir, "slot-*")].flat_map { |file| File.readlines(file, chomp: true) }
      [names, value]
    ensure
      ENV.delete("MUTINEER_SLOT_LOG")
    end
  end

  # The databases each worker daemon's mutant forks logged, by daemon pid.
  def by_worker(lines)
    lines.map { |line| line.split(" ", 2) }.group_by(&:first).transform_values { |pairs| pairs.map(&:last).uniq }
  end

  def statuses(aggregate)
    aggregate.results.map { |result| [result.id, result.status] }.sort
  end

  # The primary's adapter in this run: a server one only when DB is set and
  # the layout (if any) starts with `server`.
  def sqlite_primary?
    !%w[postgres mysql].include?(ENV["DB"]) || ENV["MUTINEER_TOPOLOGY"].to_s.start_with?("sqlite")
  end

  # The name the test logs for the base database.
  def base_database
    return File.join(APP, "storage", "test.sqlite3") if sqlite_primary?

    ENV["DB"] == "postgres" ? ENV.fetch("PGDATABASE", "mutineer_rails_test") : ENV.fetch("MYSQL_DATABASE", "mutineer_rails_test")
  end

  # The names RailsWorkerDb gives slot 0 and slot 1.
  def worker_databases
    db = Mutineer::RailsWorkerDb
    [0, 1].map do |slot|
      if sqlite_primary? then db.worker_database_path(base_database, slot)
      elsif ENV["DB"] == "postgres" then db.postgres_worker_database(base_database, slot)
      else db.mysql_worker_database(base_database, slot)
      end
    end
  end

  def skip_unless_server
    skip "set DB=postgres or DB=mysql to run the layouts with a server database" unless %w[postgres mysql].include?(ENV["DB"])
  end

  # Creates `<base>_extra` on the server of DB, once. An existing one is fine.
  def create_extra_database
    name = "#{ENV["DB"] == "postgres" ? ENV.fetch("PGDATABASE", "mutineer_rails_test") : ENV.fetch("MYSQL_DATABASE", "mutineer_rails_test")}_extra"
    script =
      if ENV["DB"] == "postgres"
        <<~RUBY
          require "pg"
          opts = { dbname: "postgres", host: ENV["PGHOST"], port: ENV["PGPORT"], user: ENV["PGUSER"], password: ENV["PGPASSWORD"] }
          conn = PG.connect(**opts.reject { |_k, v| v.to_s.empty? })
          begin
            conn.exec("CREATE DATABASE #{name}")
          rescue PG::DuplicateDatabase
            nil
          end
        RUBY
      else
        <<~RUBY
          require "mysql2"
          opts = { host: ENV["MYSQL_HOST"], port: ENV["MYSQL_PORT"]&.then { |p| Integer(p) }, username: ENV["MYSQL_USER"], password: ENV["MYSQL_PASSWORD"] }
          Mysql2::Client.new(**opts.reject { |_k, v| v.to_s.empty? }).query("CREATE DATABASE IF NOT EXISTS `#{name}`")
        RUBY
      end
    env = Mutineer::DaemonClient.new(boot: { project_root: APP }, app_root: APP).send(:app_env)
    out, status = Open3.capture2e(env, "bundle", "exec", "ruby", "-e", script, chdir: APP, unsetenv_others: true)
    assert status.success?, out
  end
end
