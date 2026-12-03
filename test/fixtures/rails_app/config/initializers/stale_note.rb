# frozen_string_literal: true

# Two ways an app can be unsafe to reload (#389).
if ENV["MUTINEER_STALE_REGISTRY"] == "1"
  # A reference to the class from before any reload.
  Rails.application.config.after_initialize { STALE_REGISTRY = [StaleNote].freeze }
end
if ENV["MUTINEER_RELOAD_UNSAFE"] == "1"
  # State that a reload drops, because it is set outside `to_prepare`.
  Rails.application.config.after_initialize { StaleNote.limit = 2 }
end
