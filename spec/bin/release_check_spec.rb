require "rails_helper"
require "open3"
require "tmpdir"

RSpec.describe "bin/release-check" do
  RELEASABLE = <<~MD
    # Changelog

    Intro text.

    ## [Unreleased]

    ## [0.2.0] - 2027-01-10

    ### Added

    - Variants for each company.

    ## [0.1.0] - 2026-12-06

    ### Added

    - A coming-soon page.
  MD

  def release_check(changelog, *args)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "CHANGELOG.md")
      File.write(path, changelog)
      notes_path = File.join(dir, "notes.md")
      stdout, stderr, status = Open3.capture3(
        "ruby", Rails.root.join("bin/release-check").to_s,
        "--changelog", path, "--notes-out", notes_path, *args
      )
      notes = File.exist?(notes_path) ? File.read(notes_path) : nil
      { stdout:, stderr:, status: status.exitstatus, notes: }
    end
  end

  it "releases the untagged top version" do
    result = release_check(RELEASABLE, "--tags", "v0.1.0")

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to eq("version=0.2.0\ntag=v0.2.0\n")
  end

  it "writes that version's changelog section as the release notes" do
    result = release_check(RELEASABLE, "--tags", "v0.1.0")

    expect(result[:notes]).to eq("### Added\n\n- Variants for each company.\n")
  end

  it "refuses while Unreleased has entries" do
    changelog = RELEASABLE.sub("## [Unreleased]\n", "## [Unreleased]\n\n### Fixed\n\n- A typo.\n")

    result = release_check(changelog, "--tags", "v0.1.0")

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to be_empty
    expect(result[:stderr]).to include("Unreleased")
  end

  it "treats an Unreleased section with only empty subheadings as empty" do
    changelog = RELEASABLE.sub("## [Unreleased]\n", "## [Unreleased]\n\n### Added\n\n### Fixed\n")

    result = release_check(changelog, "--tags", "v0.1.0")

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to eq("version=0.2.0\ntag=v0.2.0\n")
  end

  it "releases the first version when there are no tags yet (also how a retry after a failed deploy looks)" do
    first_release = RELEASABLE.sub(/## \[0\.2\.0\].*?(?=## \[0\.1\.0\])/m, "")

    result = release_check(first_release, "--tags", "")

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to eq("version=0.1.0\ntag=v0.1.0\n")
    expect(result[:notes]).to eq("### Added\n\n- A coming-soon page.\n")
  end

  it "refuses when there is no version heading" do
    result = release_check("# Changelog\n\n## [Unreleased]\n", "--tags", "")

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to be_empty
    expect(result[:stderr]).to include("Refusing to deploy: no version heading")
  end

  it "refuses when the top version heading is malformed" do
    changelog = RELEASABLE.sub("## [0.2.0] - 2027-01-10", "## [0.2] - 2027-01-10")

    result = release_check(changelog, "--tags", "v0.1.0")

    expect(result[:status]).to eq(1)
    expect(result[:stderr]).to include("## [0.2] - 2027-01-10")
  end

  it "allows a rollback to an existing tag without checking the changelog" do
    unreleasable = RELEASABLE.sub("## [Unreleased]\n", "## [Unreleased]\n\n- Not shipped yet.\n")

    result = release_check(unreleasable, "--tags", "v0.1.0,v0.2.0", "--rollback", "v0.1.0")

    expect(result[:status]).to eq(0)
    expect(result[:stdout]).to eq("version=0.1.0\ntag=v0.1.0\n")
    expect(result[:notes]).to be_nil
  end

  it "refuses a rollback to a tag that doesn't exist" do
    result = release_check(RELEASABLE, "--tags", "v0.1.0", "--rollback", "v0.0.9")

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to be_empty
    expect(result[:stderr]).to include("v0.0.9")
  end

  it "refuses a rollback to something that isn't a version tag" do
    result = release_check(RELEASABLE, "--tags", "v0.1.0,nightly", "--rollback", "nightly")

    expect(result[:status]).to eq(1)
    expect(result[:stderr]).to include("nightly")
  end

  it "refuses when the top version is already tagged" do
    result = release_check(RELEASABLE, "--tags", "v0.1.0,v0.2.0")

    expect(result[:status]).to eq(1)
    expect(result[:stdout]).to be_empty
    expect(result[:stderr]).to include("v0.2.0")
  end
end
