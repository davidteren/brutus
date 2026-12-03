# frozen_string_literal: true

require "test_helper"

class SharedLoudTest < ActiveSupport::TestCase
  def test_both_includers
    assert SharedLoudNote.new.shared_loud?(3)
    refute SharedLoudCopy.new.shared_loud?(2)
  end
end
