# frozen_string_literal: true

require "test_helper"

class KeptAnonymousNoteTest < ActiveSupport::TestCase
  def test_each_callback_runs_once
    note = AnonymousNote.new
    note.urgent?(3)

    assert_equal [:anonymous], note.save
  end
end
