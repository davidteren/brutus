# frozen_string_literal: true

require "test_helper"

class KeptRangedNoteTest < ActiveSupport::TestCase
  def test_each_validator_runs_once
    assert_kind_of Integer, RangedNote.floor
    note = RangedNote.new(title: "")
    note.valid?

    assert_equal 2, note.errors[:title].size
  end
end
