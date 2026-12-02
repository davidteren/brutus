# frozen_string_literal: true

# A def inside the superclass expression. Reload keeps the live superclass, so
# the block does not run again (#492). Full reload builds a new class.
class SuperclassBlockNote < Class.new do
  def urgent?(level)
    level > 2
  end
end
end
