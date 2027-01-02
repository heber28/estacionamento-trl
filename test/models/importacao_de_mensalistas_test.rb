require "test_helper"

class ImportacaoDeMensalistasTest < ActiveSupport::TestCase
  TODAY = Date.new(2027, 1, 2)

  def old_customer(id = 4000, **attrs)
    ImportacaoDeMensalistas::Cliente.new(**{ id:, type: "M", active: "A", blocked: "N", name: "ANA LIMA", cpf: "",
      phone: "", mobile: "", due: Date.new(2027, 1, 15) }.merge(attrs))
  end

  def old_vehicle(customer_id = 4000, plate: "DEF-5678", model: "GOL")
    ImportacaoDeMensalistas::Veiculo.new(id: 1, customer_id:, plate:, model:)
  end

  def old_usage(customer_id = 4000, last_used_on: TODAY, last_fee: 72.to_d)
    ImportacaoDeMensalistas::Uso.new(customer_id:, last_used_on:, last_fee:)
  end

  def import(customers: [ old_customer ], vehicles: [ old_vehicle ], usage: [ old_usage ], **options)
    ImportacaoDeMensalistas.new(customers:, vehicles:, usage:, today: TODAY).run(**options)
  end

  def imported(id = 4000) = Mensalista.find_by(legacy_id: id)

  test "imports a paying customer, due on the old due date" do
    assert_equal [ 4000 ], import.created
    assert_equal 72, imported.monthly_fee
    assert_equal Date.new(2027, 1, 15), imported.next_due_date
    assert_equal [ "DEF5678" ], imported.vehicles.map(&:plate)
    assert imported.active?
    assert_not imported.exempt?
  end

  test "keeps the old number as the code printed on the entry card" do
    import
    assert_equal imported, Mensalista.find_by_code("4000")
    assert_equal "4000", imported.code
  end

  test "a code already used in this system is reported, not overwritten" do
    maria = mensalistas(:maria)
    assert_no_changes -> { maria.reload.attributes } do
      result = import(customers: [ old_customer(maria.id) ], vehicles: [ old_vehicle(maria.id) ], usage: [ old_usage(maria.id) ])
      assert_equal [ maria.id ], result.problems["código já usado por mensalista cadastrado só neste sistema"]
    end
  end

  test "dry run reports the same and saves nothing" do
    assert_no_difference [ "Mensalista.count", "VeiculoMensalista.count" ] do
      assert_equal [ 4000 ], import(dry_run: true).created
    end
  end

  test "running again updates instead of duplicating" do
    import
    assert_no_difference "Mensalista.count" do
      result = import(customers: [ old_customer(name: "ANA SOUZA", due: Date.new(2027, 2, 15)) ],
                      vehicles: [ old_vehicle(plate: "GHI1J23") ], usage: [ old_usage(last_fee: 80.to_d) ])
      assert_equal [ 4000 ], result.updated
    end
    assert_equal [ "ANA SOUZA", 80, Date.new(2027, 2, 15) ],
      [ imported.name, imported.monthly_fee, imported.next_due_date ]
    assert_equal [ "GHI1J23" ], imported.vehicles.map(&:plate)
  end

  test "keeps the schedule after a payment in this system, and data missing in the old one" do
    import
    imported.update!(phone: "99999-0000", cpf: "11144477735")
    imported.receive_payment(amount: 72, payment_method: "pix", user: usuarios(:operator))
    assert_equal [ 4000 ], import(customers: [ old_customer(due: Date.new(2027, 3, 20)) ]).updated
    assert_equal Date.new(2027, 2, 15), imported.next_due_date
    assert_equal [ "99999-0000", "11144477735" ], [ imported.phone, imported.cpf ]
  end

  test "employees and authorized customers without payments are exempt" do
    import(customers: [ old_customer(1, type: "F"), old_customer(2, type: "A"), old_customer(3, type: "A") ],
           vehicles: [ old_vehicle(1, plate: "AAA1111"), old_vehicle(2, plate: "BBB2222"), old_vehicle(3, plate: "CCC3333") ],
           usage: [ old_usage(2, last_fee: nil), old_usage(3) ])
    assert_equal [ true, true, false ], [ 1, 2, 3 ].map { |id| imported(id).exempt? }
  end

  test "long overdue customers only enter if they still use the parking lot" do
    late = old_customer(due: TODAY - 61)
    assert_equal [ 4000 ], import(customers: [ late ], usage: [ old_usage(last_used_on: TODAY - 91) ]).skipped
    assert_equal [ 4000 ], import(customers: [ late ], usage: []).skipped
    assert_equal [ 4000 ], import(customers: [ late ], usage: [ old_usage(last_used_on: TODAY - 90) ]).created
  end

  test "invalid and repeated cpfs are left out and reported" do
    result = import(customers: [ old_customer(1, cpf: "11144477736"), old_customer(2, cpf: "11144477735"), old_customer(3, cpf: "11144477735") ],
                    vehicles: [ old_vehicle(1, plate: "AAA1111"), old_vehicle(2, plate: "BBB2222"), old_vehicle(3, plate: "CCC3333") ],
                    usage: [ old_usage(1), old_usage(2), old_usage(3) ])
    assert_equal [ nil ], [ 1, 2, 3 ].map { |id| imported(id).cpf }.uniq
    assert_equal [ 1 ], result.notices["entra sem CPF: inválido"]
    assert_equal [ 2, 3 ], result.notices["entra sem CPF: repetido"]
  end

  test "vehicle problems and missing fee keep the customer out" do
    assert import(vehicles: []).problems.key?("vehicles: blank_vehicles")
    assert import(vehicles: [ old_vehicle(plate: "12") ]).problems.key?("vehicles.plate: invalid")
    assert import(usage: [ old_usage(last_fee: nil) ]).problems.key?("sem valor de mensalidade pago nos últimos 400 dias")
    shared = import(customers: [ old_customer(1), old_customer(2) ], vehicles: [ old_vehicle(1), old_vehicle(2) ])
    assert_equal [ 1, 2 ], shared.problems["placa também em outro mensalista"]
    assert_nil imported
  end

  test "blocked customers enter inactive and customers from this system are untouched" do
    assert_no_changes -> { mensalistas(:maria).reload.attributes } do
      import(customers: [ old_customer(blocked: "S") ])
    end
    assert_not imported.active?
  end
end
