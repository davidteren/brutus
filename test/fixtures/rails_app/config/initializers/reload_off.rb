# frozen_string_literal: true

# An initializer that turns class reloading off after the environment file
# loaded. full_reload refuses to start (#389).
if ENV["MUTINEER_RELOAD_OFF"] == "1"
  Rails.application.config.after_initialize { Rails.application.config.cache_classes = true }
end
