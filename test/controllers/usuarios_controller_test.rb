require "test_helper"

class UsuariosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = usuarios(:admin)
    @operator = usuarios(:operator)
  end

  test "operators cannot manage users" do
    sign_in_as(@operator)
    get usuarios_path
    assert_redirected_to root_path

    assert_no_difference("Usuario.count") do
      post usuarios_path, params: { usuario: { name: "X", username: "xxx", password: "segredo123", password_confirmation: "segredo123", role: "admin" } }
    end
  end

  test "lists users" do
    sign_in_as(@admin)
    get usuarios_path
    assert_response :success
    assert_select "tbody tr", 3
  end

  test "creates a user" do
    sign_in_as(@admin)
    assert_difference("Usuario.count") do
      post usuarios_path, params: { usuario: { name: "Maria", username: "maria", role: "operator",
                                         password: "segredo123", password_confirmation: "segredo123" } }
    end
    assert_redirected_to usuarios_path
    assert Usuario.authenticate_active(username: "maria", password: "segredo123")
  end

  test "requires a password on create" do
    sign_in_as(@admin)
    assert_no_difference("Usuario.count") do
      post usuarios_path, params: { usuario: { name: "Maria", username: "maria", role: "operator", password: "", password_confirmation: "" } }
    end
    assert_response :unprocessable_content
  end

  test "updates without changing the password when blank" do
    sign_in_as(@admin)
    patch usuario_path(@operator), params: { usuario: { name: "Otávio Souza", password: "", password_confirmation: "" } }
    assert_redirected_to usuarios_path
    assert_equal "Otávio Souza", @operator.reload.name
    assert @operator.authenticate("password")
  end

  test "resets another user's password" do
    sign_in_as(@admin)
    patch usuario_path(@operator), params: { usuario: { password: "redefinida1", password_confirmation: "redefinida1" } }
    assert_redirected_to usuarios_path
    assert @operator.reload.authenticate("redefinida1")
  end

  test "deactivates a user" do
    sign_in_as(@admin)
    patch usuario_path(@operator), params: { usuario: { active: "0" } }
    assert_not @operator.reload.active?
  end

  test "admin cannot deactivate or demote themselves" do
    sign_in_as(@admin)

    patch usuario_path(@admin), params: { usuario: { active: "0" } }
    assert_response :unprocessable_content
    assert @admin.reload.active?

    patch usuario_path(@admin), params: { usuario: { role: "operator" } }
    assert_response :unprocessable_content
    assert @admin.reload.admin?
  end
end
