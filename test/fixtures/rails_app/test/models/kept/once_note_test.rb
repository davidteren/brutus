# frozen_string_literal: true

require "test_helper"

class KeptOnceNoteTest < ActiveSupport::TestCase
  def test_each_callback_runs_once
    note = OnceNote.new
    note.urgent?(3)

    assert_equal [:once, :once], note.save
  end
end
