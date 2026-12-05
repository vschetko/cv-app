# Decides whether the required CI checks passed on a commit, from the commit's
# check runs as GitHub's API returns them (GET /repos/{repo}/commits/{sha}/check-runs).
# The Deploy workflow polls it until the checks pass or fail (docs/workflow.md, "Deploy").
class CiStatus
  Result = Data.define(:state, :message)

  def initialize(check_runs:, required:)
    @check_runs = check_runs
    @required = required
  end

  def call
    failed = @required.filter_map do |name|
      run = latest[name]
      "#{name} (#{run['conclusion']})" if run&.fetch("status") == "completed" && run["conclusion"] != "success"
    end
    return Result.new(state: :failed, message: "Not deploying: #{sentence(failed)} did not pass.") if failed.any?

    pending = @required.reject { |name| latest[name]&.fetch("status") == "completed" }
    return Result.new(state: :pending, message: "Waiting for #{sentence(pending)}.") if pending.any?

    Result.new(state: :passed, message: "#{sentence(@required)} passed.")
  end

  private

  def latest
    @latest ||= @check_runs.group_by { |run| run["name"] }.transform_values { |runs| runs.max_by { |run| run["id"] } }
  end

  def sentence(names)
    names.size > 1 ? "#{names[0..-2].join(', ')} and #{names.last}" : names.first.to_s
  end
end
