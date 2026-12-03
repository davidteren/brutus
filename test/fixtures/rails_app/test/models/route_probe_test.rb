# frozen_string_literal: true

require "test_helper"

class RouteProbeTest < ActiveSupport::TestCase
  # The calls past subtotal cover more of Order. A two-worker run then logs
  # both worker databases, not only the slot that ran the one covered mutant.
  def test_route
    File.write(ENV.fetch("MUTINEER_ROUTE_LOG"), "#{File.basename(ApplicationRecord.connection_db_config.database)}\n", mode: "a") if ENV["MUTINEER_ROUTE_LOG"]
    order = Order.new(quantity: 2, unit_price_cents: 3)
    assert_equal 6, order.subtotal_cents
    assert_equal 6, order.total_cents
    refute order.free_shipping?
  end
end
