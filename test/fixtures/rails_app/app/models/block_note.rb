# frozen_string_literal: true

# #479 case 2: the concern and the class body add a block with the same code.
class BlockNote < NoteBase
  include SameBlock

  logs_block

  def urgent?(level) = level > 2
end
