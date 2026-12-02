# frozen_string_literal: true

require "test_helper"

class StaleNoteTest < ActiveSupport::TestCase
  def test_both_answers
    note = (defined?(STALE_REGISTRY) ? STALE_REGISTRY.first : StaleNote).new

    assert note.urgent?(3)
    refute note.urgent?(2)
    assert note.minor?(1)
    refute note.minor?(2)
  end

  def test_limit
    assert_equal 2, StaleNote.limit if ENV["MUTINEER_RELOAD_UNSAFE"] == "1"
  end
end
