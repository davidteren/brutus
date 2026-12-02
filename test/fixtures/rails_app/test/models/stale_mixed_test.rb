# frozen_string_literal: true

require "test_helper"

class StaleMixedTest < ActiveSupport::TestCase
  def test_new_class_unchecked_and_old_class_checked
    StaleNote.new.urgent?(3)
    StaleNote.new.minor?(1)
    note = (defined?(STALE_REGISTRY) ? STALE_REGISTRY.first : StaleNote).new

    assert note.urgent?(3)
    refute note.urgent?(2)
    assert note.minor?(1)
    refute note.minor?(2)
  end
end
