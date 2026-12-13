require "test_helper"

class AgreementTest < ActiveSupport::TestCase
  def build_agreement(**attrs)
    Agreement.new({ company_name: "Nova Empresa", free_minutes: 30 }.merge(attrs))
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
end
