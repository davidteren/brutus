# frozen_string_literal: true

require "test_helper"

class LoadSkipNoteTest < ActiveSupport::TestCase
  def test_the_load_time_skip_holds
    note = LoadSkipNote.new
    note.save
    assert_empty note.log
  end
end
