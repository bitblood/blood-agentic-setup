# frozen_string_literal: true

# Apply real labels to generated single-package and workspace manifests.
# Only the disposable fixture is changed. No GitHub token or remote required.
require "tmpdir"
require "open3"

def run(*args, fail: false)
  output, status = Open3.capture2e(*args)
  abort "Unexpected result of #{args.inspect}: #{output}" if status.success? == fail
  output
end

def commit(message)
  run("git", "add", "-A")
  run("git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "commit", "-qm", message)
end

def cli(*args, fail: false)
  run("ruby", ".github/release/release.rb", *args, fail: fail)
end

def assert(value, reason)
  abort reason unless value
end

ARGV.each do |project|
  Dir.mktmpdir("blood-package-") do |tmp|
    run("git", "clone", "-q", "--no-local", File.expand_path(project), tmp)
    Dir.chdir(tmp) do
      manifest = Dir["package.blood", "pkg/*/package.blood", "apps/*/package.blood"].fetch(0)
      baseline = File.binread(manifest)
      lock = File.binread("package.lock")
      # No change fragment, even a feat: commit does not trigger a release.
      assert(cli("preview").include?("No pending"), "Commit messages accidentally selected a version")
      cli("prepare", "minor", fail: true)
      history = []
      [["patch", "0.0.1"], ["minor", "0.1.0"], ["patch", "0.1.1"],
       ["minor", "0.2.0"], ["major", "1.0.0"]].each do |label, version|
        history << "Line #{history.length + 1} of reviewed notes."
        File.write(".changesets/message.md", "---\ntype: feature\nbreaking: false\n---\n\n#{history.last}\n")
        commit("chore: user-facing change")
        before = File.binread(manifest)
        notes = cli("preview")
        assert(notes.include?("Unreleased") && notes.include?(history.last) && !notes.include?(version),
               "Unlabeled notes must stay versionless")
        assert(File.binread(manifest) == before && run("git", "status", "--porcelain").empty?, "Preview mutates the project")
        cli("prepare", label)
        assert(File.binread(manifest) == baseline.sub('version: "0.1.0"', "version: \"#{version}\""),
               "A label must only update the version line of #{manifest}")
        assert(File.binread("package.lock") == lock, "A release changed dependency pins")
        assert(File.binread("version.txt") == "#{version}\n", "Mismatched version.txt")
        assert(!File.exist?(".changesets/message.md"), "Fragment still pending")
        record = File.read("CHANGELOG.md")
        assert(history.all? { |text| record.scan(text).length == 1 }, "Missing or duplicate notes")
        assert(cli("notes", "v#{version}").strip.end_with?(history.last), "Published notes include older releases")
        cli("verify", "v#{version}")
        cli("verify", "v99.0.0", fail: true)
        commit("chore: release")
        run("git", "tag", "v#{version}")
      end

      # A version-like comment on another line should never affect release metadata.
      File.write(manifest, baseline + "// version: \"1.0.0\"\n")
      cli("check", fail: true)
      File.write(manifest, baseline.sub('version: "0.1.0"', "version: \"1.0.0\" // internal guidance\n    version: \"1.0.0\""))
      cli("check", fail: true)
      File.write(manifest, baseline.sub('version: "0.1.0"', 'version: "1.0.0" // internal guidance'))
      cli("check")
      File.write(".changesets/minor.md", "---\ntype: fix\nbreaking: false\n---\n\nFixed the CLI.\n")
      commit("fix: retain custom manifest comments")
      cli("prepare", "minor")
      assert(File.read(manifest).include?('version: "1.1.0" // internal guidance'), "Changed a custom comment")
      puts "Verified versionless preview, label choices, five releases and preserved metadata for #{manifest}."
    end
  end
end
