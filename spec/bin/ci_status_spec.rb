require "rails_helper"
require "open3"
require "json"

RSpec.describe "bin/ci-status" do
  def check_run(name, status: "completed", conclusion: "success", id: 1)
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
    result = ci_status(check_run("test"), check_run("lint"), check_run("brakeman"), check_run("scan_js", conclusion: "failure"))

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to include("test, lint and brakeman passed")
  end

  it "is pending while a required check is still running or has not started" do
    result = ci_status(check_run("test", status: "in_progress"), check_run("lint"))

    expect(result[:status]).to eq(2)
    expect(result[:stdout]).to include("Waiting for test and brakeman")
  end

  it "fails as soon as a required check finished without succeeding, even while others still run" do
    result = ci_status(
      check_run("test", conclusion: "failure"), check_run("lint", conclusion: "cancelled"),
      check_run("brakeman", status: "queued")
    )

    expect(result[:status]).to eq(1)
    expect(result[:stderr]).to include("Refusing to deploy: test (failure) and lint (cancelled) did not pass.")
  end

  it "does not count a skipped check as passed" do
    result = ci_status(check_run("test"), check_run("lint"), check_run("brakeman", conclusion: "skipped"))

    expect(result[:status]).to eq(1)
    expect(result[:stderr]).to include("brakeman (skipped)")
  end

  it "judges each check by its latest run, so a successful re-run replaces a failure" do
    result = ci_status(
      check_run("test", id: 7), check_run("test", conclusion: "failure", id: 3),
      check_run("lint", id: 4), check_run("brakeman", id: 5)
    )

    expect(result[:status]).to eq(0)
  end

  it "refuses without a list of required checks" do
    result = ci_status(check_run("test"), required: "")

    expect(result[:status]).to eq(1)
    expect(result[:stderr]).to include("--required LIST is required")
  end
end
