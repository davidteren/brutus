# frozen_string_literal: true

# A concern hook the full-reload daemon must run again (#397).
module Stamped
  extend ActiveSupport::Concern

  included do
    before_validation :stamp
  end

  def stamp
    @stamped = true
  end

  def stamped?
    @stamped == true
  end
end
