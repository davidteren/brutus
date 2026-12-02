# frozen_string_literal: true

require_relative "test_helper"
require "mutineer/daemon_client"

# 2.0 (#244 U5): a worker database that fails in a mutant fork ends the run.
# The daemon replies `worker_db_failed`, and the client raises DaemonBootError,
# which the CLI maps to exit 3. Zero-dependency: the reply is stubbed.
class DaemonProvisionTest < Minitest::Test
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

  # An ordinary error reply stays one errored mutant.
  def test_an_error_reply_is_still_one_errored_mutant
    client = client_replying("id" => 8, "verdict" => "error", "details" => "RuntimeError: boom")
    assert_equal "error", client.request(id: 8, payload: { "code" => "" }, tests: [], timeout: 5)
    assert_equal "RuntimeError: boom", client.last_cause
  end
end
