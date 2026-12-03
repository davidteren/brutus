# frozen_string_literal: true

require "test_helper"

class ExtraRuleTest < ActiveSupport::TestCase
  def test_strict
    assert ExtraRule.new.strict?(3)
    refute ExtraRule.new.strict?(2)
  end
end
