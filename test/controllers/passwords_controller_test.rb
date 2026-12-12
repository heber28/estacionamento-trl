require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:operator)
    sign_in_as(@user)
  end

  test "edit" do
    get edit_password_path
    assert_response :success
  end

  test "changes own password" do
    patch password_path, params: { current_password: "password",
                                   user: { password: "novasenha1", password_confirmation: "novasenha1" } }
    assert_redirected_to root_path
    assert @user.reload.authenticate("novasenha1")
  end

  test "requires the current password" do
    patch password_path, params: { current_password: "errada",
                                   user: { password: "novasenha1", password_confirmation: "novasenha1" } }
    assert_response :unprocessable_content
    assert @user.reload.authenticate("password")
  end

  test "rejects blank new password" do
    patch password_path, params: { current_password: "password", user: { password: "", password_confirmation: "" } }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Senha não pode ficar em branco"
  end

  test "rejects mismatched confirmation" do
    patch password_path, params: { current_password: "password",
                                   user: { password: "novasenha1", password_confirmation: "outra1234" } }
    assert_response :unprocessable_content
    assert @user.reload.authenticate("password")
  end
end
