# frozen_string_literal: true

# Reload cannot place a def in this hook block, because the
# block names a method at run time. Full reload runs the block again.
module Loudness
  extend ActiveSupport::Concern

  included do
    def loud?(level)
      level > 2
    end

    kind = :public
    send(kind, :loud?)
  end
end
