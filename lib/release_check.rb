# Decides whether the Deploy workflow may release, from CHANGELOG.md and the
# existing tags. See docs/workflow.md ("Deploy") and ADR 0003.
class ReleaseCheck
  Result = Data.define(:version, :notes) do
    def tag = "v#{version}"
  end

  class Refusal < StandardError; end

  VERSION_TAG = /\Av(\d+\.\d+\.\d+)\z/
  VERSION_HEADING = /\A## \[(\d+\.\d+\.\d+)\] - \d{4}-\d{2}-\d{2}\s*\z/

  # changelog is not read for a rollback.
  def initialize(changelog:, tags:, rollback: nil)
    @changelog = changelog
    @tags = tags
    @rollback = rollback
  end

  def call
    return rollback if @rollback

    if unreleased_entries?
      raise Refusal, "## [Unreleased] has entries: open a release pull request first (docs/workflow.md, Releases)."
    end

    heading = sections.keys.find { |h| h != "## [Unreleased]" }
    raise Refusal, "no version heading below ## [Unreleased] in the changelog." unless heading
    unless heading.match?(VERSION_HEADING)
      raise Refusal, "the top version heading must look like \"## [0.1.0] - 2026-12-06\", got: #{heading}"
    end

    result = Result.new(version: heading[VERSION_HEADING, 1], notes: sections[heading])
    if @tags.include?(result.tag)
      raise Refusal, "#{result.tag} is already tagged: add a new version with a release pull request, or roll back with --rollback."
    end

    result
  end

  private

  def rollback
    raise Refusal, "#{@rollback} is not a version tag like v0.1.0." unless @rollback.match?(VERSION_TAG)
    raise Refusal, "#{@rollback} does not exist, so there is nothing to roll back to." unless @tags.include?(@rollback)

    Result.new(version: @rollback[VERSION_TAG, 1], notes: nil)
  end

  # Empty subheadings such as a leftover "### Added" are not entries.
  def unreleased_entries?
    sections.fetch("## [Unreleased]", "").lines.any? { |line| !line.strip.empty? && !line.start_with?("### ") }
  end

  # "## ..." heading line => the text below it, up to the next "## " heading.
  def sections
    @sections ||= @changelog.call.split(/^(?=## )/).filter_map do |chunk|
      next unless chunk.start_with?("## ")

      heading, body = chunk.split("\n", 2)
      [ heading.strip, body.to_s.strip ]
    end.to_h
  end
end
