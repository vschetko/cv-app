class BaseCv::ImportedSection < ApplicationRecord
  self.table_name = "base_cv_imported_sections"

  validates :section, presence: true, uniqueness: true
end
