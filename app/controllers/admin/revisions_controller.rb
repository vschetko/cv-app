class Admin::RevisionsController < Admin::BaseController
  LIST_COLUMNS = %i[id created_at summary restored_from_id].freeze

  def index
    @revisions = Revision.newest_first.select(*LIST_COLUMNS).to_a
    @current_id = Revision.maximum(:id)
    @times = @revisions.to_h { [ it.id, it.created_at ] }
  end

  def show
    @revision = Revision.find(params[:id])
    @changes_made = @revision.changes_made
    @changes_on_restore = @revision.current? ? [] : @revision.changes_on_restore
    @restored_from = @revision.restored_from&.created_at
  end

  def restore
    revision = Revision.find(params[:id])
    if Revision.restore(revision)
      redirect_to admin_revisions_path, notice: "Restored the CV as it was at #{admin_time(revision.created_at)}", status: :see_other
    else
      redirect_to admin_revision_path(revision), notice: "Nothing to restore: the CV already matches this Revision", status: :see_other
    end
  end

  private

  def admin_time(time) = helpers.admin_time(time)
end
