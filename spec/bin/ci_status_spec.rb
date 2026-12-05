require "rails_helper"
require "open3"
require "json"

RSpec.describe "bin/ci-status" do
  def run(name, status: "completed", conclusion: "success", id: 1)
    { id:, name:, status:, conclusion: status == "completed" ? conclusion : nil }
  end

  def ci_status(*check_runs, required: "test,lint,brakeman")
    stdout, stderr, status = Open3.capture3(
      "ruby", Rails.root.join("bin/ci-status").to_s, "--required", required,
      stdin_data: JSON.generate(total_count: check_runs.size, check_runs:)
    )
    { stdout:, stderr:, status: status.exitstatus }
  end

  it "passes when every required check succeeded" do
    result = ci_status(run("test"), run("lint"), run("brakeman"), run("scan_js", conclusion: "failure"))

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to include("test, lint and brakeman passed")
  end

  it "is pending while a required check is still running or has not started" do
    result = ci_status(run("test", status: "in_progress"), run("lint"))

    expect(result[:status]).to eq(2)
    expect(result[:stdout]).to include("Waiting for test and brakeman")
  end

  it "fails as soon as a required check finished without succeeding, even while others still run" do
    result = ci_status(
      run("test", conclusion: "failure"), run("lint", conclusion: "cancelled"),
      run("brakeman", status: "queued")
    )

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to include("test (failure)", "lint (cancelled)")
  end

  it "does not count a skipped check as passed" do
    result = ci_status(run("test"), run("lint"), run("brakeman", conclusion: "skipped"))

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to include("brakeman (skipped)")
  end

  it "judges each check by its latest run, so a successful re-run replaces a failure" do
    result = ci_status(
      run("test", id: 7), run("test", conclusion: "failure", id: 3),
      run("lint", id: 4), run("brakeman", id: 5)
    )

    expect(result[:status]).to eq(0)
  end
end
