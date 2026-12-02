# frozen_string_literal: true

# A class that a boot-time registry can hold (#389).
class StaleNote
  class << self
    attr_accessor :limit
  end

  def urgent?(level)
    level > 2
  end

  def minor?(level) = level < 2
end
