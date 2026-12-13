require "test_helper"

# Capybara 3.40 limpa os dados entre testes com Storage.clearDataForOrigin e
# origin "*", que o Chrome 159+ recusa ("* is not a valid URL"). Os testes
# só dependem do cookie de sessão, então basta apagar todos os cookies.
module ChromeStorageResetWorkaround
  private
    def execute_cdp(cmd, params = {})
      if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
        super("Network.clearBrowserCookies")
      else
        super
      end
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageResetWorkaround)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 900 ]

  def sign_in_as(user, password: "password")
    visit new_session_path
    fill_in "Usuário", with: user.username
    fill_in "Senha", with: password
    click_on "Entrar"
    assert_no_current_path new_session_path
  end
end
