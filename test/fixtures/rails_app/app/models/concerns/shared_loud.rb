# frozen_string_literal: true

# One def on one line, included by two classes. Method coverage lists both
# owners, and a line with two entries used to be skipped (#389).
module SharedLoud
  extend ActiveSupport::Concern

  included do
    def shared_loud?(level) = level > 2
  end
end
