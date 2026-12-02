# frozen_string_literal: true

# #479 case 3: the same validator option name as the class body, another value.
module MinTitle
  extend ActiveSupport::Concern

  included do
    validates :title, length: { minimum: 1 }
  end
end
