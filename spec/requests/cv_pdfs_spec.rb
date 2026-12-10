require "rails_helper"

RSpec.describe "CV PDF download", type: :request do
  def store(locale, content) = CvPdf.path(locale).write(content)

  it "downloads the English CV PDF from /cv.pdf" do
    store("en", "%PDF-en")

    get "/cv.pdf"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/pdf")
    expect(response.body).to eq("%PDF-en")
    expect(response.headers["Content-Disposition"]).to start_with('attachment; filename="Valerii-Shchetko-CV.pdf"')
    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    expect(response.headers["Cache-Control"]).to eq("max-age=300, public")
  end

  it "downloads the Polish CV PDF from /pl/cv.pdf" do
    store("pl", "%PDF-pl")

    get "/pl/cv.pdf"

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("%PDF-pl")
    expect(response.headers["Content-Disposition"]).to start_with('attachment; filename="Valerii-Shchetko-CV-PL.pdf"')
  end

  it "serves the current file for any digest in the link" do
    store("en", "%PDF-en")

    get "/cv.pdf", params: { r: "0123456789abcdef" }

    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("%PDF-en")
    expect(response.headers["Cache-Control"]).to eq("max-age=300, public")
  end

  it "answers 404 when the PDF hasn't been rendered" do
    get "/cv.pdf"

    expect(response).to have_http_status(:not_found)
  end

  it "has no PDF at other paths" do
    store("en", "%PDF-en")

    get "/cv"
    expect(response).to have_http_status(:not_found)

    get "/en/cv.pdf"
    expect(response).to have_http_status(:not_found)
  end
end
