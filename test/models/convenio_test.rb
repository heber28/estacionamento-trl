require "test_helper"

class ConvenioTest < ActiveSupport::TestCase
  def build_agreement(**attrs)
    Convenio.new({ company_name: "Nova Empresa", free_minutes: 30 }.merge(attrs))
  end

  test "valid agreement" do
    assert build_agreement.valid?
  end

  test "normalizes company name" do
    assert_equal "Nova Empresa", build_agreement(company_name: "  Nova   Empresa ").company_name
  end

  test "requires company name" do
    assert_not build_agreement(company_name: " ").valid?
  end

  test "company name is unique ignoring case" do
    agreement = build_agreement(company_name: "ACME LTDA")
    assert_not agreement.valid?
    assert agreement.errors.of_kind?(:company_name, :taken)
  end

  test "free minutes must be a positive integer" do
    assert_not build_agreement(free_minutes: nil).valid?
    assert_not build_agreement(free_minutes: 0).valid?
    assert_not build_agreement(free_minutes: 1.5).valid?
  end

  test "unlimited agreement has no free minutes" do
    agreement = build_agreement(unlimited: true, free_minutes: 30)
    assert agreement.save
    assert_nil agreement.reload.free_minutes
  end

  test "turning off unlimited requires free minutes again" do
    agreement = build_agreement(unlimited: true, free_minutes: nil)
    agreement.save!
    assert_not agreement.update(unlimited: false)
    assert agreement.update(unlimited: false, free_minutes: 60)
  end
end
