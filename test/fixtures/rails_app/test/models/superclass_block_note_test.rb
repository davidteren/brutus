# frozen_string_literal: true

require "test_helper"

class SuperclassBlockNoteTest < ActiveSupport::TestCase
  def test_urgent
    assert SuperclassBlockNote.new.urgent?(3)
    refute SuperclassBlockNote.new.urgent?(2)
  end
end
