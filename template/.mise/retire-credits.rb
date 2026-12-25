# Copier excludes this retired file to protect handwritten acknowledgements.
# Only remove the unmodified boilerplate or an old list of known Git authors
# during the upgrade, before the new answers are committed.
require "digest"
require "open3"

path = "CONTRIBUTORS.md"
exit unless File.file?(path) && !File.symlink?(path)
exit unless File.file?(".copier-answers.yml") && !File.symlink?(".copier-answers.yml")
answers, status = Open3.capture2e("git", "show", "HEAD:.copier-answers.yml")
exit unless status.success? && answers.match?(/^_commit: v0\.[12]\.0$/)
current = File.read(".copier-answers.yml")[/^_commit: (v\d+\.\d+\.\d+)$/, 1]
exit if !current || %w[v0.1.0 v0.2.0].include?(current)
original, status = Open3.capture2e("git", "show", "HEAD:#{path}")
exit unless status.success? && original.valid_encoding? && original.b == File.binread(path)

boilerplate = original.sub(/^(<!-- BEGIN MANAGED contributors -->\n)((?:- [^\n]+\n)*)(?=<!-- END MANAGED contributors -->$)/, '\1')
rows = Regexp.last_match(2)
if rows && Digest::SHA256.hexdigest(boilerplate) == "a8d56994ad89f9b4af8b8cf753ef607672693af570dbca3502f47c4154a31e64"
  authors, status = Open3.capture2e("git", "shortlog", "--summary", "--group=author", "--group=trailer:co-authored-by", "HEAD")
  # Match exactly how the old updater rendered a name, including Markdown escapes.
  known = authors.force_encoding("UTF-8").scrub.lines.map do |line|
    name = line.sub(/\A\s*\d+\t/, "").unicode_normalize(:nfc).gsub(/\p{Cf}/, "").gsub(/[[:space:][:cntrl:]]+/, " ").strip
    escaped = name.gsub(/[\\\x60*_\[\]()<>!&#|~@:]/) { |c| "&##{c.ord};" }
    "- #{escaped}\n"
  end
  if status.success? && (rows.lines - known).empty?
    File.unlink(path)
    puts "Removed the retired generated #{path}."
    exit
  end
end
puts "Kept #{path} for review. The old credit updater has been retired."
