#!/usr/bin/env bash
# Check the template by default or pass a generated project's root.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
cd "${1:-$repo/template}"

ruby -ryaml - "$@" <<'RUBY'
guide = File.read("AGENTS.md")
shared = guide.scan(/<!-- BEGIN MANAGED blood-agentic-setup -->(.*?)<!-- END MANAGED blood-agentic-setup -->/m)
abort "Expected one managed section in AGENTS.md" unless shared.length == 1
abort "Missing Claude instructions" unless File.readlines("CLAUDE.md", chomp: true).include?("@AGENTS.md")
expected = shared.first.first.scan(/`(blood|bb-[a-z0-9-]+)`/).flatten.uniq.sort
abort "Missing official skill in the guide" unless expected.include?("blood")
# Only generated projects acquire the upstream skill, through mise.
expected.delete("blood") if ARGV.empty?
select_shared = ->(path) do
  names = Dir.children(path).select { |name| File.directory?(File.join(path, name)) }
  next names.sort if ARGV.empty?
  # A consumer can keep its own skills, even ones that use a similar prefix.
  (names & expected).sort
end
skills = select_shared.call(".agents/skills")
abort "Skill index mismatch: #{expected} vs #{skills}" unless skills == expected
abort "Claude skill names do not match" unless select_shared.call(".claude/skills") == skills

docs = ["AGENTS.md", "CLAUDE.md"]
docs << "../docs/agent-skills.md" if ARGV.empty?
skills.each do |name|
  dir = ".agents/skills/#{name}"
  entry = "#{dir}/SKILL.md"
  abort "#{name}: expected one entry point" unless Dir["#{dir}/**/SKILL.md"] == [entry] && !File.symlink?(dir)
  header, body = File.read(entry).match(/\A---\r?\n(.+?)\r?\n---\r?\n(.*)\z/m)&.captures
  abort "#{name}: missing frontmatter or instructions" if body.to_s.strip.empty?
  meta = YAML.safe_load(header)
  valid = name.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/) && name.size <= 64
  abort "#{name}: invalid skill name" unless valid && meta.is_a?(Hash) && meta["name"] == name
  desc = meta["description"]
  abort "#{name}: invalid description" unless desc.is_a?(String) && desc.strip.size.between?(1, 1024)

  link = ".claude/skills/#{name}/SKILL.md"
  abort "#{link}: Blood dependencies disallow symlinks" if File.symlink?(File.dirname(link)) || File.symlink?(link)
  alias_header = File.read(link)[/\A---\r?\n(.+?)\r?\n---\r?\n/m, 1]
  abort "#{name}: Claude metadata drift" unless alias_header && YAML.safe_load(alias_header) == meta
  abort "#{name}: Claude should load the canonical skill" unless File.read(link).include?("](../../../#{entry})")
  docs << link
  docs.concat(Dir["#{dir}/**/*.md"])
end
docs.each do |file|
  File.read(file).scan(/\]\(([^)]+)\)/).flatten.each do |ref|
    next if ref.start_with?("https://", "http://", "#")
    target = File.join(File.dirname(file), ref.split("#").first)
    abort "#{file}: broken link #{ref}" unless File.exist?(target)
  end
end
puts "#{skills.size} skills, references and Claude entry points verified"
RUBY

if [[ ${BLOOD_SKILL_EXAMPLES:-0} == 1 ]]; then
  [[ $# == 1 ]] || { echo "Pass a generated project after setup" >&2; exit 1; }
  official=$(mise run agent:skill)
  version=$(cat "$official/.version")
  [[ $(mise run blood -- --version) == "blood $version "* ]] || { echo "Compiler and skill versions differ" >&2; exit 1; }
  compiler=$(cd "$official/../.." && pwd)/blood
  [[ -x $compiler && -s $official/SKILL.md ]]
  scratch=$(mktemp -d "${TMPDIR:-/tmp}/blood-skill-tests.XXXXXXXX")
  trap 'rm -rf "$scratch"' EXIT
  # Upstream dev examples may use newer syntax. Exercise the pinned compiler's examples.
  cp "$official"/examples/{hello,memfs,defer,concurrency}.blood "$scratch/"
  ruby -e 'puts File.read(ARGV[0]).match(/^```blood\n(.*?)^```/m)[1]' \
    .agents/skills/bb-testing/references/properties.md > "$scratch/properties_tests.blood"
  (
    cd "$scratch"
    export BLOOD_TOOLCHAIN=local BLOOD_OFFLINE=1
    printf 'Package { name: "examples" }\n' > package.blood
    "$compiler" check
    "$compiler" map --sig hello.blood | grep -F 'greet('
    "$compiler" show --callers hello.greet | grep -F 'hello.main'
    "$compiler" test
    "$compiler" test -k 'suffix length' --seeds 20:4
    "$compiler" test 'sample.suffix length' --seed 20 --trace --engine vm > trace.txt
    "$compiler" test -k 'suffix tape' --fuzz 4
    "$compiler" build hello.main -o hello
    [[ $(./hello) == 'hello, world' ]]
  )
fi
