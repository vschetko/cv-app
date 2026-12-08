require "rails_helper"

RSpec.describe "Skill chips", type: :system, js: true do
  green = "rgba(52, 211, 153, 1)" # --cv-available, as WebDriver reports it
  amber = "rgba(251, 191, 36, 1)" # --cv-accent, the hover colour

  # The pointer stays over the chip after each click, so these also check
  # that hovering a pressed chip keeps it green, and an unpressed one amber.
  it "turns a skill green when pressed and back when pressed again" do
    visit "/"
    chip = find(".cv-skills .cv-chip[role='button']", text: "PostgreSQL")

    chip.click
    expect(page).to have_css(".cv-chip[role='button'][aria-pressed='true']", text: "PostgreSQL")
    expect(chip).to match_style("color" => green)

    chip.click
    expect(page).to have_css(".cv-chip[role='button'][aria-pressed='false']", text: "PostgreSQL")
    expect(chip).to match_style("color" => amber)
  end

  it "marks a tapped skill group on touch screens, like hovering does with a mouse" do
    visit "/"
    tap = ->(text) { page.execute_script("arguments[0].dispatchEvent(new PointerEvent('pointerdown', { pointerType: 'touch', bubbles: true }))", find("dt", text: text)) }

    tap.call("Data")
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1, text: "PostgreSQL")

    tap.call("Cloud & DevOps")
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1, text: "Terraform")
  end

  it "lets the languages be pressed the same way, level included" do
    visit "/"
    chip = find(".cv-chip[role='button']", text: "Polish: B2")

    chip.click
    expect(page).to have_css(".cv-chip[role='button'][aria-pressed='true']", text: "Polish: B2")
    expect(chip).to match_style("color" => green)
    expect(chip.find("strong")).to match_style("color" => green)

    chip.click
    expect(page).to have_css(".cv-chip[role='button'][aria-pressed='false']", text: "Polish: B2")
  end

  it "toggles a skill from the keyboard with Enter and Space, like a native button" do
    visit "/"
    chip = find(".cv-skills .cv-chip[role='button']", text: "PostgreSQL")
    page.execute_script("arguments[0].focus()", chip)
    scroll_before = page.evaluate_script("window.scrollY")

    chip.send_keys(:enter)
    expect(page).to have_css(".cv-chip[aria-pressed='true']", text: "PostgreSQL")

    chip.send_keys(:space)
    expect(page).to have_css(".cv-chip[aria-pressed='false']", text: "PostgreSQL")
    expect(page.evaluate_script("window.scrollY")).to eq(scroll_before)
  end

  it "gives each list of chips one Tab stop, with the arrow keys moving inside it" do
    visit "/"
    data = find("dt", text: "Data").find(:xpath, "..")

    expect(data.all(".cv-chip[tabindex='0']").map(&:text)).to eq([ "PostgreSQL" ])
    expect(page).to have_css(".cv-skills .cv-chip[tabindex='0']", count: 5) # one per skill group

    first = data.find(".cv-chip", text: "PostgreSQL")
    page.execute_script("arguments[0].focus()", first)
    first.send_keys(:arrow_right)
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("MySQL")

    page.driver.browser.switch_to.active_element.send_keys(:end)
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("dbt")

    page.driver.browser.switch_to.active_element.send_keys(:arrow_right) # wraps around
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("PostgreSQL")
    expect(data.all(".cv-chip[tabindex='0']").map(&:text)).to eq([ "PostgreSQL" ])

    page.driver.browser.switch_to.active_element.send_keys(:arrow_left) # and back
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("dbt")

    page.driver.browser.switch_to.active_element.send_keys(:home)
    expect(page.evaluate_script("document.activeElement.textContent")).to eq("PostgreSQL")
  end
end
