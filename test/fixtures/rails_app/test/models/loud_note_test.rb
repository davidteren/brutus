# frozen_string_literal: true

require "test_helper"

class LoudNoteTest < ActiveSupport::TestCase
  def test_loud
    assert LoudNote.new.loud?(3)
    refute LoudNote.new.loud?(2)
  end
end
