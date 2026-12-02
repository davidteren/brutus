# frozen_string_literal: true

require "test_helper"

class KeptBlockNoteTest < ActiveSupport::TestCase
  def test_each_callback_runs_once
    note = BlockNote.new
    note.urgent?(3)

    assert_equal [Object, Object], note.save
  end
end
