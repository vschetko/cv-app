# Capybara 3.40 (the latest release) ends every Chrome session reset with the
# DevTools call Storage.clearDataForOrigin(origin: "*"). Chrome 158 rejects "*"
# as an invalid URL, which errors every JavaScript system spec after it runs.
# Clear the cookies through WebDriver instead. Remove this once Capybara stops
# passing "*" there.
require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

module ChromeResetWithoutWildcardOrigin
  def execute_cdp(cmd, params = {})
    return browser.manage.delete_all_cookies if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
