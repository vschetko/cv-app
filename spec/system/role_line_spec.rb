require "rails_helper"

RSpec.describe "Job titles and dates", type: :system, js: true do
  before { cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 2, mobile: true) }
  after { cdp("Emulation.clearDeviceMetricsOverride") }

  it "centres the dates on the title's line when both fit on one line" do
    visit "/"
    rows = page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".cv-role")].map((row) => {
        const middle = (element) => {
          const range = document.createRange()
          range.selectNodeContents(element)
          const rect = range.getBoundingClientRect()
          return (rect.top + rect.bottom) / 2
        }
        return [ middle(row.querySelector("span")), middle(row.querySelector(".cv-period")) ]
      })
    JS
    one_line = rows.select { |title, dates| (title - dates).abs < 10 }

    expect(one_line).not_to be_empty
    one_line.each { |title, dates| expect(dates).to be_within(1).of(title) }
  end
end
