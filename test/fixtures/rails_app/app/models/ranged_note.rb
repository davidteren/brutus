# frozen_string_literal: true

# #479 case 3: the concern and the class body validate :title with `minimum:`.
# The class body's value comes from a method, so a mutant can change it.
class RangedNote
  include ActiveModel::Model
  include MinTitle

  attr_accessor :title

  def self.floor = 3 - 1

  validates :title, length: { minimum: floor }
end
