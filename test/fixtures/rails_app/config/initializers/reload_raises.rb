# frozen_string_literal: true

# A class-body-style boot hook that raises the second time it runs. The boot
# is the first run. A full_reload fork reloads and runs it again (#389).
if ENV["MUTINEER_RELOAD_RAISES"] == "1"
  Rails.application.config.to_prepare do
    $mutineer_reload_raises = $mutineer_reload_raises.to_i + 1
    raise "full_reload probe: the app raised on its second load" if $mutineer_reload_raises > 1
  end
end
