# frozen_string_literal: true

require "test_helper"

class KeptStampedNoteTest < ActiveSupport::TestCase
  def test_each_callback_runs_once
    note = StampedNote.new
    note.urgent?(3)

    assert_equal [:stamp, :stamp], note.save
  end
end
