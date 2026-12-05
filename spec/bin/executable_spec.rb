require "rails_helper"
require "open3"

# Git records the executable bit, and GitHub Actions runs bin/ scripts directly.
# On a checkout where git ignores file modes (core.fileMode=false, as under WSL
# on a Windows drive), chmod +x never reaches the index, so check git itself.
RSpec.describe "bin/ scripts" do
  it "are executable in git" do
    stdout, status = Open3.capture2("git", "ls-files", "-s", "bin", chdir: Rails.root.to_s)
    expect(status).to be_success

    not_executable = stdout.lines.map(&:split).reject { |mode, *| mode == "100755" }.map(&:last)
    expect(not_executable).to be_empty, "not executable in git: #{not_executable.join(', ')} " \
                                         "(fix with git update-index --chmod=+x)"
  end
end
