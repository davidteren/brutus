# frozen_string_literal: true

require_relative "test_helper"
require "mutineer/daemon_client"
require "mutineer/daemon_server"
require "mutineer/rails_worker_db"
require "minitest/mock"

# 2.0 (#244 U5): a worker database that fails in a mutant fork ends the run.
# The daemon replies `worker_db_failed`, and the client raises DaemonBootError,
# which the CLI maps to exit 3. Zero-dependency: the reply is stubbed.
class DaemonProvisionTest < Minitest::Test
  # A RuntimeError subclass that is not RailsWorkerDb::RunLocked.
  class NotRunLocked < RuntimeError; end

  # A client whose pipes are stand-ins and whose next reply is `reply`.
  def client_replying(reply)
    client = Mutineer::DaemonClient.new(boot: {}, app_root: Dir.pwd, errio: StringIO.new)
    client.instance_variable_set(:@stdin, StringIO.new)
    client.define_singleton_method(:read_line) { |_timeout = nil| reply }
    client
  end

  def test_a_worker_db_failed_reply_ends_the_run
    details = "#{Mutineer::ChildCause::WORKER_DB_FAILED}RuntimeError: copying db/test.sqlite3 failed"
    client = client_replying("id" => 7, "verdict" => "worker_db_failed", "details" => details)
    err = assert_raises(Mutineer::DaemonBootError) do
      client.request(id: 7, payload: { "code" => "" }, tests: [], timeout: 5)
    end
    assert_equal details, err.message
  end

  # 20-D2 KTD4: only an error RailsWorkerDb raises on purpose is "refused",
  # the one kind that can start the in-process fallback.
  def test_failure_kind_is_refused_only_for_an_error_raised_on_purpose
    cases = {
      Mutineer::RailsWorkerDb::RunLocked.new("another Mutineer run is using app_test") => "locked",
      NotImplementedError.new("worker-DB isolation needs a SQLite database file") => "refused",
      RuntimeError.new("could not provision app_test-mutineer-0 from app_test: permission denied") => "refused",
      NoMethodError.new("undefined method") => "error",
      Errno::EACCES.new("db/test.sqlite3-mutineer.lock") => "error",
      NotRunLocked.new("a subclass") => "error"
    }
    cases.each do |error, kind|
      reply = with_worker_db_raising(error) { daemon.send(:provision_slots, 2) }
      assert_equal({ "ok" => false, "error" => "#{error.class}: #{error.message}", "kind" => kind }, reply,
                   error.class.to_s)
    end
  end

  # A boot failure has two kinds only: an error of the app's own boot file
  # must never read as a refusal.
  def test_a_boot_file_error_has_kind_error
    out = StringIO.new
    daemon.instance_variable_set(:@output, out)
    urls = Mutineer::Redaction.extra_urls
    begin
      daemon.stub(:exit!, ->(_code) { throw :exited }) do
        Mutineer::OutputFilter.stub(:install, :started) do
          Mutineer::OutputFilter.stub(:uninstall, nil) do
            catch(:exited) { daemon.send(:boot!, "boot" => "/nonexistent/mutineer/boot.rb") }
          end
        end
      end
    ensure
      daemon.instance_variable_set(:@output, nil)
      Mutineer::Redaction.extra_urls = urls
    end
    reply = JSON.parse(out.string)
    assert_equal false, reply["ready"]
    assert_equal "error", reply["kind"]
  end

  # The class follows the reply kind. No kind, or no reply, is a plain
  # DaemonBootError, so a lost signal stops the run.
  def test_provision_raises_the_class_of_the_reply_kind
    assert_nil client_replying("ok" => true).provision(2)
    {
      { "ok" => false, "error" => "NotImplementedError: x", "kind" => "refused" } => Mutineer::WorkerDatabaseRefused,
      { "ok" => false, "error" => "RunLocked: x", "kind" => "locked" } => Mutineer::RunLockHeld,
      { "ok" => false, "error" => "NoMethodError: x", "kind" => "error" } => Mutineer::DaemonBootError,
      { "ok" => false, "error" => "RuntimeError: x" } => Mutineer::DaemonBootError,
      nil => Mutineer::DaemonBootError
    }.each do |reply, klass|
      error = assert_raises(Mutineer::DaemonBootError) { client_replying(reply).provision(2) }
      assert_equal klass, error.class, reply.inspect
    end
  end

  # The one worker of the one-worker fallback boots as "base": no routing,
  # no lock, no copy, even when the app has ActiveRecord.
  def test_a_base_worker_routes_nothing
    db = Mutineer::RailsWorkerDb
    calls = []
    db.stub(:available?, true) do
      db.stub(:ruby_schema_path, "db/schema.rb") do
        db.stub(:prepare_worker!, -> { calls << :lock }) do
          db.stub(:provision, ->(_n) { calls << :copy }) do
            daemon.send(:setup_worker_db, "rails" => true, "db_role" => "base")
          end
        end
      end
    end
    assert_nil daemon.instance_variable_get(:@worker_db)
    assert_nil daemon.instance_variable_get(:@schema_path)
    assert_empty calls
  ensure
    daemon.instance_variable_set(:@worker_db, nil)
  end

  # The client turns routing off with one command, and a missing reply stops the run.
  def test_use_base_database_needs_an_ok_reply
    assert_nil client_replying("ok" => true).use_base_database
    assert_raises(Mutineer::DaemonBootError) { client_replying(nil).use_base_database }
    dead = client_replying("ok" => true)
    dead.define_singleton_method(:send_line) { |_msg| raise Errno::EPIPE }
    assert_raises(Mutineer::DaemonBootError) { dead.use_base_database }
  end

  # An ordinary error reply stays one errored mutant.
  def test_an_error_reply_is_still_one_errored_mutant
    client = client_replying("id" => 8, "verdict" => "error", "details" => "RuntimeError: boom")
    assert_equal "error", client.request(id: 8, payload: { "code" => "" }, tests: [], timeout: 5)
    assert_equal "RuntimeError: boom", client.last_cause
  end

  private

  def daemon = Mutineer::DaemonServer

  # Runs the block with a worker database whose provision raises `error`.
  def with_worker_db_raising(error)
    worker_db = Object.new
    worker_db.define_singleton_method(:provision) { |_slots| raise error }
    daemon.instance_variable_set(:@worker_db, worker_db)
    yield
  ensure
    daemon.instance_variable_set(:@worker_db, nil)
  end
end
