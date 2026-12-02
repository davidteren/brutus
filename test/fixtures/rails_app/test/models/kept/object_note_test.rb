# frozen_string_literal: true

require "test_helper"

class KeptObjectNoteTest < ActiveSupport::TestCase
  def test_each_callback_runs_once
    note = ObjectNote.new
    note.urgent?(3)

    assert_equal [:stamper, :stamper], note.save
  end
end
