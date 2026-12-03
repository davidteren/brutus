# frozen_string_literal: true

require "test_helper"

# Runs no line of crate.rb or stamped.rb. The clean check still has to run it
# when a macro operator is selected (#397).
class CrateCountTest < ActiveSupport::TestCase
  def test_there_are_no_items_yet
    assert_equal 0, CrateItem.count
  end
end
