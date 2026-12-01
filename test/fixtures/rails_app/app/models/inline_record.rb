# frozen_string_literal: true

# A class with an inline connection that config/database.yml does not
# declare, as some apps have (#337). It is always defined, because the
# eager-load tests load every model file. MUTINEER_INLINE_POOL=boot or
# =lazy gives it its own pool on storage/inline.sqlite3; see
# config/initializers/inline_pool.rb for when that pool is registered.
class InlineRecord < ActiveRecord::Base
  self.abstract_class = true

  if ENV["MUTINEER_INLINE_POOL"]
    establish_connection(adapter: "sqlite3", database: Rails.root.join("storage/inline.sqlite3").to_s, timeout: 5000)
  end
end
