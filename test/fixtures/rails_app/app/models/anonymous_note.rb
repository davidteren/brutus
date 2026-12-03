# frozen_string_literal: true

# #479 case 5: the callback is a new anonymous class on each load.
class AnonymousNote < NoteBase
  before_save(Class.new { def self.before(note) = note.log << :anonymous })

  def urgent?(level) = level > 2
end
