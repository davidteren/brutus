# frozen_string_literal: true

require "test_helper"

class RouteProbeTest < ActiveSupport::TestCase
  def test_route
    File.write(ENV.fetch("MUTINEER_ROUTE_LOG"), "#{File.basename(ApplicationRecord.connection_db_config.database)}\n", mode: "a") if ENV["MUTINEER_ROUTE_LOG"]
    assert_equal 6, Order.new(quantity: 2, unit_price_cents: 3).subtotal_cents
  end
end
