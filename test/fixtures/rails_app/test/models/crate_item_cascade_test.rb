# frozen_string_literal: true

require "test_helper"

# Kills the dependent: :destroy option without running a line of crate.rb.
# The item is created through CrateItem, and crate.rb defines no method.
class CrateItemCascadeTest < ActiveSupport::TestCase
  def test_destroying_a_crate_leaves_no_item
    crate = Crate.create!(label: "box")
    CrateItem.create!(crate: crate)
    crate.destroy!
    assert_equal 0, CrateItem.count
  end
end
