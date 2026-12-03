# frozen_string_literal: true

# Probe: in autoload_paths only, so Rails does not eager load it.
class ExtraRule
  def strict?(level)
    level > 2
  end
end
