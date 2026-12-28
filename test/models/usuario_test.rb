require "test_helper"

class UsuarioTest < ActiveSupport::TestCase
  def build_user(**attrs)
    Usuario.new({ name: "Novo", username: "novo", password: "segredo123", role: "operator" }.merge(attrs))
  end

  test "normalizes username" do
    assert_equal "joao.silva", build_user(username: "  Joao.Silva ").username
  end

  test "valid user" do
    assert build_user.valid?
  end

  test "username format and uniqueness" do
    assert_not build_user(username: "ab").valid?
    assert_not build_user(username: "joão").valid?
    user = build_user(username: "OTAVIO")
    assert_not user.valid?
    assert user.errors.of_kind?(:username, :taken)
  end

  test "password must have at least 8 characters" do
    user = build_user(password: "1234567")
    assert_not user.valid?
    assert user.errors.of_kind?(:password, :too_short)
  end

  test "authenticate_active only accepts active users" do
    assert_equal usuarios(:operator), Usuario.authenticate_active(username: "otavio", password: "password")
    assert_nil Usuario.authenticate_active(username: "otavio", password: "wrong")
    assert_nil Usuario.authenticate_active(username: "inacio", password: "password")
  end

  test "deactivating a user ends their sessions" do
    user = usuarios(:operator)
    user.sessions.create!
    user.update!(active: false)
    assert_empty user.sessions.reload
  end
end
