# frozen_string_literal: true

require "test_helper"

# #621: a mutant of ApplicationRecord reloads its class body, and with it the
# `connects_to` (MUTINEER_CONNECTS_TO), in a daemon fork. The query makes the
# fork use its primary pool, so a pool that left the worker database is seen.
class ApplicationRecordTest < ActiveSupport::TestCase
  test "page size, with a query on the primary" do
    assert_equal 5, Order.count
    assert_equal 25, ApplicationRecord.page_size
    assert_equal 40, ApplicationRecord.max_pages
    assert_equal 2, ApplicationRecord.min_pages
    assert_equal 4, ApplicationRecord.half
  end
end
