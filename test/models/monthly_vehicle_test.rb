require "test_helper"

class MonthlyVehicleTest < ActiveSupport::TestCase
  def build_vehicle(plate)
    MonthlyVehicle.new(monthly_customer: monthly_customers(:maria), plate: plate)
  end

  test "normalizes plate" do
    assert_equal "DEF5678", build_vehicle(" def-5678 ").plate
  end

  test "accepts old and Mercosul plates" do
    assert build_vehicle("DEF-5678").valid?
    assert build_vehicle("RIO2A18").valid?
  end

  test "rejects malformed plates" do
    %w[ AB1234 ABCD123 1BC2345 ABC12345 ].each do |plate|
      assert_not build_vehicle(plate).valid?, plate
    end
  end

  test "plate is unique across customers" do
    vehicle = MonthlyVehicle.new(monthly_customer: monthly_customers(:former), plate: "abc-1234")
    assert_not vehicle.valid?
    assert vehicle.errors.of_kind?(:plate, :taken)
  end
end
