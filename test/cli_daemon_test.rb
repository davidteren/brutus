# frozen_string_literal: true

require_relative "test_helper"
require "open3"
require "rbconfig"
require "tmpdir"
require "fileutils"
require "minitest/mock"
require "mutineer/config"
require "mutineer/cli"

# #26/#27 Phase 2 (U8): the --daemon opt-in flag + its usage guards. Drives the real
# binary so flag parsing + validation exit codes are exercised end to end; the two
# usage errors fire during validation, before any daemon boots, so this stays in the
# zero-dep suite (no fixture app bundle needed).
class CliDaemonTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  BIN  = File.join(ROOT, "bin", "mutineer")

  def mutineer(*args)
    Open3.capture3(RbConfig.ruby, "-I#{File.join(ROOT, 'lib')}", BIN, *args, chdir: Dir.tmpdir)
  end

  # KTD-10: --daemon and --test-command are two backends; combining them is a usage
  # error (exit 2), never a silent pick.
  def test_daemon_with_test_command_is_a_usage_error
    _, err, status = mutineer("run", "x.rb", "--test", "t.rb", "--daemon", "--test-command", "run %{files}")
    assert_equal 2, status.exitstatus
    assert_includes err, "choose one backend"
  end

  # The daemon must boot an app; --daemon with neither --rails nor --boot is a usage
  # error (exit 2).
  def test_daemon_without_rails_or_boot_is_a_usage_error
    _, err, status = mutineer("run", "x.rb", "--test", "t.rb", "--daemon")
    assert_equal 2, status.exitstatus
    assert_includes err, "needs an app to boot"
  end

  # --daemon --rails clears the daemon usage checks; the run still fails later (the
  # fixture app isn't present in the tmp dir), but NOT with a daemon usage error —
  # proving the guard accepts the valid combo rather than rejecting it.
  def test_daemon_with_rails_passes_daemon_validation
    _, err, status = mutineer("run", "x.rb", "--test", "t.rb", "--daemon", "--rails")
    refute_includes err, "needs an app to boot"
    refute_includes err, "choose one backend"
    refute_equal 0, status.exitstatus
  end

  def test_daemon_with_rspec_is_a_usage_error
    _, err, status = mutineer("run", "x.rb", "--test", "t_spec.rb", "--daemon", "--rails",
                              "--framework", "rspec")
    assert_equal 2, status.exitstatus
    assert_includes err, "supports only --framework minitest"
  end

  # Framework re-detect after autopair: auto-inferred *_spec.rb tests must not
  # bypass the daemon RSpec guard when the user never passed --framework.
  def test_daemon_rejects_auto_detected_rspec_after_autopair
    require "fileutils"
    Dir.mktmpdir("mutineer-rspec-auto") do |dir|
      FileUtils.mkdir_p(File.join(dir, "lib"))
      FileUtils.mkdir_p(File.join(dir, "spec"))
      File.write(File.join(dir, "lib", "widget.rb"), "class Widget; def x; 1; end; end\n")
      File.write(File.join(dir, "spec", "widget_spec.rb"),
                 "RSpec.describe(Widget) { it('x') { expect(1).to eq(1) } }\n")
      _, err, status = Open3.capture3(
        RbConfig.ruby, "-I#{File.join(ROOT, 'lib')}", BIN,
        "run", "lib/widget.rb", "--daemon", "--boot", "lib/widget.rb",
        chdir: dir
      )
      assert_equal 2, status.exitstatus, err
      assert_includes err, "supports only --framework minitest"
    end
  end

  # PR #183 review: the daemon never reads the in-process time limits, so a
  # value the user set says it is ignored instead of doing nothing silently.
  def test_daemon_warns_that_timeout_flags_have_no_effect
    _, err, = mutineer("run", "x.rb", "--test", "t.rb", "--daemon", "--rails", "--timeout", "30",
                       "--capture-timeout", "300")
    assert_includes err, "--timeout has no effect with --daemon (it applies to in-process runs only); ignoring it."
    refute_includes err, "--capture-timeout has no effect", "the daemon's coverage capture reads it"
  end

  def test_daemon_forces_reload_when_redefine_requested
    _, err, status = mutineer("run", "x.rb", "--test", "t.rb", "--daemon", "--rails",
                              "--strategy", "redefine")
    assert_includes err, "forcing reload"
    refute_includes err, "supports only --framework"
    # Still fails later (no real app in tmpdir), not as a strategy usage hard-exit.
    refute_equal 0, status.exitstatus
  end

  # --daemon is settable in .mutineer.yml (KNOWN_KEYS) with boolean coercion.
  def test_daemon_is_a_known_config_key_with_boolean_coercion
    assert_includes Mutineer::KNOWN_KEYS, "daemon"
    assert_equal true,  Mutineer::Config.parse(:daemon, true, file: "f")
    assert_equal true,  Mutineer::Config.parse(:daemon, "true", file: "f")
    assert_equal false, Mutineer::Config.parse(:daemon, false, file: "f")
  end

  # `shared_databases` naming the primary database is found only after the app
  # boots. The daemon backend raises ConfigError then, and the CLI must report
  # it as a usage error (exit 2), not a backtrace.
  def test_a_config_error_during_the_run_is_a_usage_error
    config = Mutineer::Config.new(sources: ["x.rb"], tests: [], project_root: Dir.tmpdir, framework: "minitest")
    status = nil
    _out, err = capture_io do
      Mutineer::CLI.stub(:validate!, nil) do
        Mutineer::CLI.stub(:execute, ->(_) { raise Mutineer::ConfigError, "shared_databases lists primary" }) do
          status = assert_raises(SystemExit) { Mutineer::CLI.run(config) }
        end
      end
    end

    assert_equal 2, status.status
    assert_includes err, "mutineer: shared_databases lists primary"
  end

  # --- 20-D2: the in-process fallback (CLI.collect_run) ---

  # A Runner.execute stand-in that raises `error` on its first call and
  # records the path of each call.
  def runner_raising_once(error, calls)
    lambda do |config|
      calls << [config.daemon, config.jobs, config.strategy, config.daemon_by_default?]
      raise error if calls.size == 1

      [Mutineer::AggregateResult.new([]), {}, {}]
    end
  end

  def default_daemon_config(extra = {})
    Mutineer::Config.resolve({ rails: true, tests: ["test/order_test.rb"], jobs: 4 }.merge(extra), {})
  end

  def test_collect_run_runs_one_more_time_in_process
    refusal = Mutineer::WorkerDatabaseRefused.new("NotImplementedError: worker-DB isolation needs a file or named database")
    calls = []
    config = default_daemon_config
    _out, err = capture_io do
      Mutineer::Runner.stub(:execute, runner_raising_once(refusal, calls)) { Mutineer::CLI.collect_run(config) }
    end
    assert_equal [[true, 4, "reload", true], [false, 1, "redefine", false]], calls
    assert_equal 1, err.scan("This run uses the in-process fallback: one worker, in this process.").size
    assert_includes err, "worker-DB isolation needs a file or named database"
    refute_includes err, "applies to this in-process run"

    calls = []
    timed = default_daemon_config(timeout: 30)
    _out, err = capture_io do
      Mutineer::Runner.stub(:execute, runner_raising_once(refusal, calls)) { Mutineer::CLI.collect_run(timed) }
    end
    assert_includes err, "[mutineer] --timeout applies to this in-process run."

    calls = []
    written = default_daemon_config(daemon: true)
    Mutineer::Runner.stub(:execute, runner_raising_once(refusal, calls)) do
      assert_raises(Mutineer::WorkerDatabaseRefused) { Mutineer::CLI.collect_run(written) }
    end
    assert_equal 1, calls.size
  end

  # KTD5: the fallback takes no lock, so a held lock must stop the run. Any
  # other daemon error is not a refusal either.
  def test_collect_run_does_not_fall_back_for_a_lock_or_an_unexpected_error
    [Mutineer::RunLockHeld.new("another Mutineer run is using db"), Mutineer::DaemonBootError.new("boom")].each do |error|
      calls = []
      config = default_daemon_config
      Mutineer::Runner.stub(:execute, runner_raising_once(error, calls)) do
        assert_raises(error.class) { Mutineer::CLI.collect_run(config) }
      end
      assert_equal 1, calls.size, error.class.to_s
      assert config.daemon, error.class.to_s
    end
  end

  # R13: an exit 3 of a default-daemon run names --no-daemon, except for a
  # held lock, whose message already says another run uses the database.
  def test_a_default_daemon_boot_failure_names_no_daemon
    hint = "the daemon is the default for a Minitest --rails run. Pass --no-daemon (or daemon: false) to run in-process."
    cases = [
      [default_daemon_config, Mutineer::DaemonBootError.new("daemon failed to boot"), true],
      [default_daemon_config, Mutineer::RunLockHeld.new("another Mutineer run is using db"), false],
      [default_daemon_config(daemon: true), Mutineer::DaemonBootError.new("daemon failed to boot"), false]
    ]
    cases.each do |config, error, named|
      config.sources = ["app/models/order.rb"]
      err = nil
      Mutineer::CLI.stub(:validate!, nil) do
        Mutineer::CLI.stub(:execute, ->(_config) { raise error }) do
          _out, err = capture_io do
            status = assert_raises(SystemExit) { Mutineer::CLI.run(config) }
            assert_equal 3, status.status
          end
        end
      end
      assert_equal named, err.include?(hint), "#{error.class} #{config.daemon_by_default?}: #{err}"
      assert_includes err, error.message
    end
  end

  # A --test-command run neither reloads nor redefines, so the report names
  # no strategy and the baseline check stays quiet.
  def test_a_test_command_run_reports_no_strategy
    config = Mutineer::Config.new(test_command: "bin/rails test %{files}", strategy: "reload")
    assert_nil Mutineer::CLI.run_strategy(config)
    assert_equal "test_command", Mutineer::CLI.backend_name(config)
    baseline = Mutineer::Baseline.new("summary" => { "id_format" => 2, "strategy" => "redefine" })
    _out, err = capture_io { Mutineer::CLI.warn_baseline_strategy(baseline, config) }
    assert_empty err
  end

  # R17: a baseline from the other strategy can show a survivor that the
  # path made. A baseline with no recorded strategy (1.x) prints nothing.
  def test_a_baseline_from_another_strategy_warns
    config = default_daemon_config
    text = "the baseline was recorded with redefine and this run uses reload"
    { "redefine" => true, "reload" => false, nil => false }.each do |stored, warns|
      summary = { "id_format" => 2 }
      summary["strategy"] = stored if stored
      baseline = Mutineer::Baseline.new("summary" => summary)
      stored ? assert_equal(stored, baseline.strategy) : assert_nil(baseline.strategy)
      _out, err = capture_io { Mutineer::CLI.warn_baseline_strategy(baseline, config) }
      assert_equal warns, err.include?(text), stored.inspect
    end
  end

  # #380: a spec directory is expanded before the daemon check, so the RSpec
  # rejection fires. The check exits before a daemon starts.
  def test_daemon_rejects_a_spec_directory_before_startup
    Dir.mktmpdir("mutineer-daemon-spec") do |proj|
      FileUtils.mkdir_p(File.join(proj, "lib"))
      FileUtils.mkdir_p(File.join(proj, "spec"))
      File.write(File.join(proj, "lib", "calc.rb"), "class Calc; def n(a); a + 1; end; end\n")
      File.write(File.join(proj, "spec", "calc_spec.rb"), "RSpec.describe(Calc) { it('ok') { } }\n")
      out, err, status = Open3.capture3(
        RbConfig.ruby, "-I#{File.join(ROOT, 'lib')}", BIN,
        "run", "lib/calc.rb", "--rails", "--daemon", "--test", "spec", chdir: proj
      )
      assert_equal 2, status.exitstatus, err
      assert_includes err, "--daemon supports only --framework minitest"
      assert_empty out
    end
  end
end
