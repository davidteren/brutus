# frozen_string_literal: true

# No autoloader manages this file. An initializer requires it (#389).
module FixtureRounding
  def self.cents(value)
    value.round + 0
  end
end
