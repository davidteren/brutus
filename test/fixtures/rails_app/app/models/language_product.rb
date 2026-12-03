# frozen_string_literal: true

# Rails copy of the #493 fixture. The class body calls the macro, so the
# blocks are stored when this class loads (#507).
class LanguageProduct < LanguageRecord
  language_field

  def label
    "product"
  end
end
