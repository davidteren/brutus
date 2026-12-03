# frozen_string_literal: true

# #479 case 6: the class body adds its second identical callback only on its
# first run, so a second run adds fewer copies than the class has.
class OnceNote < NoteBase
  before_save { log << :once }
  @done ||= before_save { log << :once }

  def urgent?(level) = level > 2
end
