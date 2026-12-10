require "rails_helper"

RSpec.describe "Controls on touch screens", type: :system, js: true do
  CONTROLS = %w[.cv-download .cv-theme .cv-contact-link a.cv-language-option .cv-project-repo .cv-footer-link].freeze

  before do
    cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 2, mobile: true)
    cdp("Emulation.setTouchEmulationEnabled", enabled: true, maxTouchPoints: 5)
    render_cv_pdfs
  end

  after do
    cdp("Emulation.setTouchEmulationEnabled", enabled: false)
    cdp("Emulation.clearDeviceMetricsOverride")
  end

  def look(element) = page.evaluate_script(<<~JS, element)
    ((control) => [control, ...control.querySelectorAll("*")].map((e) => {
      const style = getComputedStyle(e)
      return [style.color, style.backgroundColor, style.opacity, style.transform, style.fill].join(" ")
    }))(arguments[0])
  JS

  CONTROLS.each do |selector|
    it "keeps #{selector} as it was after the pointer has been on it" do
      visit "/"
      control = all(selector, visible: true).first
      resting = look(control)
      control.hover
      sleep 0.3

      expect(look(control)).to eq(resting)
    end
  end
end
