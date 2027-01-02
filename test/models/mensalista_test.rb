require "test_helper"

class MensalistaTest < ActiveSupport::TestCase
  def build_customer(plates: [ "DEF5678" ], **attrs)
    customer = Mensalista.new({ name: "Ana Lima", monthly_fee: 280, due_day: 15 }.merge(attrs))
    plates.each { |plate| customer.vehicles.build(plate: plate) }
    customer
  end

  test "valid customer" do
    assert build_customer.valid?
  end

  test "normalizes name, cpf and blank optional fields" do
    customer = build_customer(name: "  Ana   Lima ", cpf: "111.444.777-35", phone: " ", notes: "  ")
    assert_equal "Ana Lima", customer.name
    assert_equal "11144477735", customer.cpf
    assert_nil customer.phone
    assert_nil customer.notes
    assert_nil build_customer(cpf: "").cpf
  end

  test "cpf must be valid and unique when present" do
    assert_not build_customer(cpf: "111.444.777-36").valid?
    customer = build_customer(cpf: "529.982.247-25")
    assert_not customer.valid?
    assert customer.errors.of_kind?(:cpf, :taken)
  end

  test "requires name, positive fee and due day between 1 and 31" do
    assert_not build_customer(name: " ").valid?
    assert_not build_customer(monthly_fee: 0).valid?
    assert_not build_customer(due_day: 0).valid?
    assert_not build_customer(due_day: 32).valid?
    assert_not build_customer(due_day: 1.5).valid?
    assert build_customer(due_day: 31).valid?
  end

  test "exempt customer has no fee and is never overdue" do
    customer = build_customer(monthly_fee: nil, exempt: true, started_on: 3.months.ago.to_date)
    assert customer.save
    assert_equal 0, customer.monthly_fee
    assert_not customer.overdue?
    payment = customer.receive_payment(amount: 10, payment_method: "pix", user: usuarios(:operator))
    assert payment.errors.of_kind?(:base, :exempt_customer)
  end

  test "requires at least one vehicle" do
    customer = build_customer(plates: [])
    assert_not customer.valid?
    assert customer.errors.of_kind?(:vehicles, :blank_vehicles)
  end

  test "rejects the same plate twice in one form" do
    customer = build_customer(plates: [ "DEF5678", "def-5678" ])
    assert_not customer.valid?
    assert customer.errors.of_kind?(:vehicles, :repeated_plate)
  end

  test "code is the zero-padded id and is found as typed" do
    customer = mensalistas(:maria)
    code = customer.code
    assert_equal customer.id.to_s.rjust(4, "0"), code
    [ code, code.sub(/\A0+/, ""), " #{code} " ].each do |typed|
      assert_equal customer, Mensalista.find_by_code(typed), typed
    end
    assert_nil Mensalista.find_by_code("#{code}-4")
    assert_nil Mensalista.find_by_code("abc")
    assert_nil Mensalista.find_by_code("")
    assert_nil Mensalista.find_by_code("0")
  end

  test "removing the last vehicle is not allowed" do
    customer = mensalistas(:former)
    assert_not customer.update(vehicles_attributes: [ { id: veiculos_mensalistas(:former_car).id, _destroy: "1" } ])
    assert customer.errors.of_kind?(:vehicles, :blank_vehicles)
  end
end
