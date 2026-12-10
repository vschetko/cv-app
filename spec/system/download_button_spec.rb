require "rails_helper"

RSpec.describe "CV PDF download button", type: :system, js: true do
  CONTRAST = <<~JS.freeze
    (() => {
      const rgb = (value) => value.match(/[\\d.]+/g).slice(0, 3).map(Number);
      const channel = (v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
      const luminance = ([r, g, b]) => 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
      const link = document.querySelector(".cv-download");
      let opacity = 1;
      for (let node = link; node; node = node.parentElement) opacity *= Number(getComputedStyle(node).opacity);
      const background = rgb(getComputedStyle(document.documentElement).getPropertyValue("--cv-background").trim().replace(/^#(..)(..)(..)$/, (_, r, g, b) => `rgb(${parseInt(r, 16)}, ${parseInt(g, 16)}, ${parseInt(b, 16)})`));
      const text = rgb(getComputedStyle(link).color).map((c, i) => opacity * c + (1 - opacity) * background[i]);
      const [light, dark] = [luminance(text), luminance(background)].sort((a, b) => b - a);
      return (light + 0.05) / (dark + 0.05);
    })()
  JS

  before { render_cv_pdfs }

  after do
    page.execute_script("localStorage.clear()")
    emulate_media
  end

  def colours = page.evaluate_script(<<~JS)
    (() => { const style = getComputedStyle(document.querySelector(".cv-download")); return [style.color, style.backgroundColor] })()
  JS

  it "turns green under the pointer" do
    visit "/"
    resting = colours
    find(".cv-download").hover
    sleep 0.3

    expect(colours).not_to eq(resting)
  end

  %w[light dark].each do |scheme|
    it "keeps its label at AA text contrast in the #{scheme} theme" do
      emulate_media(color_scheme: scheme)
      visit "/"

      expect(page).to have_css("html[data-theme='#{scheme}']", visible: :all)
      expect(page.evaluate_script(CONTRAST)).to be >= 4.5
    end
  end
end
