require "rails_helper"

RSpec.describe SectionForm do
  subject(:form) { described_class.new(Education.newest_first, fields: %i[degree_en school_en start_year end_year]) }

  let!(:older) { create(:education, degree_en: "BSc", start_year: 2001, end_year: 2004) }
  let!(:newer) { create(:education, degree_en: "MSc", start_year: 2004, end_year: 2006) }

  it "names itself and its rows after the model, as form_with and fields_for expect" do
    expect(form.model_name.param_key).to eq("education")
    expect(form.rows_name).to eq("educations")
    expect(form.educations).to eq([ newer, older ])
    expect(form).to respond_to(:educations_attributes=)
    expect(form.permitted).to eq([ { educations_attributes: [ :id, "degree_en", "school_en", "start_year", "end_year", :_destroy ] } ])
  end

  it "updates, builds and destroys rows from nested attributes in one save" do
    expect(form.update(educations_attributes: {
      "0" => { id: older.id.to_s, _destroy: "1" },
      "1" => { id: newer.id.to_s, degree_en: "MSc (Hons)" },
      "2" => { degree_en: "PhD", school_en: "UCL", start_year: "2006", end_year: "2010", _destroy: "0" },
      "3" => { degree_en: "Skipped", _destroy: "1" }
    })).to be(true)

    expect(Education.newest_first.pluck(:degree_en)).to eq([ "PhD", "MSc (Hons)" ])
    expect(form.rows.map(&:degree_en)).to eq([ "MSc (Hons)", "PhD" ])
  end

  it "takes a list of rows as well as an indexed hash" do
    form.update(educations_attributes: [ { id: newer.id, degree_en: "MA" } ])

    expect(newer.reload.degree_en).to eq("MA")
  end

  it "assigns only the fields it was given" do
    form.update(educations_attributes: { "0" => { id: newer.id, degree_pl: "Magister", degree_en: "MA" } })

    expect(newer.reload).to have_attributes(degree_en: "MA", degree_pl: nil)
  end

  it "saves nothing when one row is invalid, and numbers the errors as the form shows the rows" do
    result = form.update(educations_attributes: {
      "0" => { id: newer.id, degree_en: "" },
      "1" => { id: older.id, _destroy: "1" },
      "2" => { degree_en: "PhD", school_en: "UCL", start_year: "2010", end_year: "2006" }
    })

    expect(result).to be(false)
    expect(form.errors.full_messages).to eq([
      "Education 1: Degree (EN) can't be blank",
      "Education 2: End year can't be before the start year"
    ])
    expect(Education.pluck(:degree_en)).to contain_exactly("BSc", "MSc")
    expect(form.rows.find { _1.id == older.id }).to be_marked_for_destruction
  end

  it "refuses a row from outside its scope" do
    form = described_class.new(Education.where(id: newer.id), fields: %i[degree_en])

    expect { form.update(educations_attributes: { "0" => { id: older.id, degree_en: "Forged" } }) }
      .to raise_error(ActiveRecord::RecordNotFound)
    expect(older.reload.degree_en).to eq("BSc")
  end
end
