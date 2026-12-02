# frozen_string_literal: true

# #479 case 4: the concern and the class body add a stateless callback object.
class ObjectNote < NoteBase
  include ObjectStamps

  before_save Stamper.new

  def urgent?(level) = level > 2
end
