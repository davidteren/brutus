# frozen_string_literal: true

# #479 case 2: the concern adds a block callback through a class method, and
# the class body calls that method too. Both blocks have the same code, and
# each captures a value that is new on each call.
module SameBlock
  extend ActiveSupport::Concern

  class_methods do
    def logs_block
      tag = Object.new
      before_save { log << tag.class }
    end
  end

  included do
    logs_block
  end
end
