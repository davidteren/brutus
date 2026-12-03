# frozen_string_literal: true

# #479 case 4: a callback object with no state.
class Stamper
  def before(note) = note.log << :stamper
end
