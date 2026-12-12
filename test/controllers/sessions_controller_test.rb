require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "pages require login" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "new" do
    get new_session_path
    assert_response :success
    assert_select "input[name=username]"
  end

  test "login with valid credentials" do
    post session_path, params: { username: "Otavio", password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "login returns to the requested page" do
    get history_tickets_path
    post session_path, params: { username: "otavio", password: "password" }
    assert_redirected_to history_tickets_url
  end

  test "login with invalid credentials" do
    post session_path, params: { username: "otavio", password: "wrong" }

    assert_redirected_to new_session_path(username: "otavio")
    assert_nil cookies[:session_id]
    assert_equal "Usuário ou senha inválidos.", flash[:alert]
  end

  test "inactive user cannot log in" do
    post session_path, params: { username: "inacio", password: "password" }
    assert_nil cookies[:session_id]
  end

  test "deactivated user loses access immediately" do
    user = users(:operator)
    sign_in_as(user)
    get root_path
    assert_response :success

    user.update!(active: false)
    get root_path
    assert_redirected_to new_session_path
  end

  test "logout" do
    sign_in_as(users(:operator))

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
