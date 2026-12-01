# frozen_string_literal: true

# MUTINEER_INLINE_POOL=boot loads InlineRecord when the app has booted, so
# its pool exists before any test (a parallel run then uses one worker).
# MUTINEER_INLINE_POOL=lazy leaves it to the first test that names the class
# (a parallel mutant then scores error), unless MUTINEER_EAGER_LOAD=1 loads
# it at boot (#337).
if ENV["MUTINEER_INLINE_POOL"] == "boot"
  Rails.application.config.after_initialize { InlineRecord }
end
