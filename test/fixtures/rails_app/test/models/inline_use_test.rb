# frozen_string_literal: true

require "test_helper"

# Uses the InlineRecord connection in a test, so with MUTINEER_INLINE_POOL
# set a parallel fork has used a database outside its worker copy (#337).
class InlineUseTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "the inline connection answers" do
    assert_equal 1, InlineRecord.connection.select_value("SELECT 1").to_i
    assert_equal 6, WorkerSlot.pad(6)
    assert_equal 6, WorkerSlot.trim(6)
    assert_equal 6, WorkerSlot.keep(6)
    assert_equal 6, WorkerSlot.split(6)
    assert_equal 6, WorkerSlot.lift(6)
    assert_equal 6, WorkerSlot.drop(6)
  end
end
