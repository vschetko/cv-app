class Revision < ApplicationRecord
  belongs_to :restored_from, class_name: "Revision", optional: true

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  after_create_commit :refresh_cv_pdf, unless: :first?

  def self.record
    transaction do
      result = yield
      record_current if result
      result
    end
  end

  def self.record_current(restored_from: nil, created_at: Time.current)
    snapshot = BaseCv::Snapshot.capture
    latest = newest_first.first
    diff = BaseCv::Snapshot::Diff.new(latest&.snapshot, snapshot)
    return if latest && diff.empty?

    create!(snapshot:, restored_from:, summary: diff.summary, created_at:, updated_at: created_at)
  end

  def self.restore(revision)
    transaction do
      BaseCv::Snapshot.restore(revision.snapshot)
      record_current(restored_from: revision)
    end
  end

  def first? = !Revision.where(id: ...id).exists?

  def current? = !Revision.where("id > ?", id).exists?

  def previous = Revision.where(id: ...id).order(id: :desc).first

  def changes_made
    previous_snapshot = previous&.snapshot
    previous_snapshot ? BaseCv::Snapshot::Diff.new(previous_snapshot, snapshot).changes : []
  end

  def changes_on_restore = BaseCv::Snapshot::Diff.new(BaseCv::Snapshot.capture, snapshot).changes

  private

  def refresh_cv_pdf = CvPdf.refresh_later
end
