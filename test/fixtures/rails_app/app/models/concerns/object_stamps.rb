# frozen_string_literal: true

# #479 case 4: the same stateless callback object as the class body.
module ObjectStamps
  extend ActiveSupport::Concern

  included do
    before_save Stamper.new
  end
end
