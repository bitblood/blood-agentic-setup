# frozen_string_literal: true

# Run from the repository root. Only package.rb is language-specific.
require 'open3'
require_relative 'package'

# Release notes are UTF-8, even when a minimal container sets no locale.
Encoding.default_external = Encoding::UTF_8

module Release
  extend self
  BUMPS = %w[patch minor major].freeze
  VERSION = /(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)/
  SECTIONS = {
    'breaking' => 'Breaking changes', 'feature' => 'Features', 'fix' => 'Fixes',
    'change' => 'Changes', 'performance' => 'Performance', 'security' => 'Security',
    'deprecated' => 'Deprecations', 'removed' => 'Removals', 'docs' => 'Documentation'
  }.freeze
  Plan = Struct.new(:paths, :notes, :tag, :credits)
  class AwaitingTag < StandardError; end

  def command(*args, input: '')
    output, error, result = Open3.capture3(*args, stdin_data: input)
    raise "#{args.first} failed: #{error.strip}" unless result.success?
    output
  end

  def git(*args)
    command('git', *args).chomp
  end

  def current_version
    version = ReleasePackage.version
    raise 'Expected a package version X.Y.Z' unless /\A#{VERSION}\z/.match?(version)
    version
  end

  # A deliberately small front matter grammar. There is no per-change version input.
  def parse(path)
    error = "#{path}: expected type, breaking: true or false, and a description. See .changesets/README.md"
    raise error if File.symlink?(path) || !File.file?(path) || File.size(path) > 65_536
    text = File.read(path, encoding: 'UTF-8').gsub("\r\n", "\n")
    header, body = text.delete_prefix("---\n").split("\n---\n", 2)
    raise error unless text.start_with?("---\n") && body && !body.strip.empty? && !text.include?("\0")
    fields = header.lines.map { |line| line.strip.split(/:\s*/, 2) }
    raise error unless fields.length == 2 && fields.map(&:first).sort == %w[breaking type]
    type, breaking = fields.to_h.values_at('type', 'breaking')
    raise error if type == 'breaking' || !SECTIONS.key?(type) || !%w[true false].include?(breaking)
    [breaking == 'true' ? 'breaking' : type, body.strip]
  end

  def changes
    raise 'Use a real .changesets directory' if File.symlink?('.changesets')
    return {} unless Dir.exist?('.changesets')
    entries = {}
    Dir.children('.changesets').sort.each do |name|
      next if name == 'README.md'
      raise "Invalid changeset name #{name.inspect}" unless /\A[a-zA-Z0-9][a-zA-Z0-9._-]*\.md\z/.match?(name)
      path = ".changesets/#{name}"
      entries[path] = parse(path)
    end
    entries
  end

  def next_tag(bump)
    raise 'Choose patch, minor or major' unless BUMPS.include?(bump)
    raise 'Fetch complete Git history and tags' if git('rev-parse', '--is-shallow-repository') == 'true'
    versions = git('tag', '--merged', 'HEAD', '--list', 'v*').lines.map(&:strip)
    parts = versions.grep(/\Av#{VERSION}\z/).map { |v| v[1..-1].split('.').map(&:to_i) }.max || [0, 0, 0]
    # Do not start a second release while publication of the previous merge is pending.
    if File.file?('CHANGELOG.md') && File.read('CHANGELOG.md').start_with?("# Changelog\n\n## v#{current_version}\n")
      raise AwaitingTag, 'After the previous tag publishes, run Release selection on the default branch to refresh.' if parts.join('.') != current_version
    end
    index = %w[major minor patch].index(bump)
    parts[index] += 1
    ((index + 1)..2).each { |i| parts[i] = 0 }
    tag = "v#{parts.join('.')}"
    raise "Tag #{tag} already exists on another branch" unless git('tag', '--list', tag).empty?
    tag
  end

  def plan(bump = nil)
    current_version
    entries = changes
    return nil if entries.empty?
    credits = block_given? ? yield(entries.keys) : {}
    groups = entries.group_by { |_, (section, _)| section }
    notes = SECTIONS.map do |key, title|
      next unless groups[key]
      items = groups[key].map do |path, (_, text)|
        logins = credits.dig(path, 1) || []
        links = logins.map { |login| "[@#{login}](https://github.com/#{login})" }
        separator = text.include?("\n") ? "\n\n  " : " — "
        suffix = links.empty? ? '' : separator + links.join(', ')
        "- #{text.gsub("\n", "\n  ")}#{suffix}"
      end
      "### #{title}\n\n#{items.join("\n")}"
    end.compact.join("\n\n")
    Plan.new(entries.keys, notes, bump && next_tag(bump), credits)
  end

  # Always regenerate from the trusted base, never from a previous PR's files.
  def prepare(candidate)
    raise 'No pending changesets' unless candidate
    raise 'Expected a clean checkout' unless git('status', '--porcelain').empty?
    raise 'CHANGELOG.md cannot be a symlink' if File.symlink?('CHANGELOG.md')
    history = File.file?('CHANGELOG.md') ? File.read('CHANGELOG.md').sub(/\A# Changelog\s*/i, '') : ''
    if candidate.tag
      ReleasePackage.apply(candidate.tag.delete_prefix('v'))
      candidate.paths.each { |path| File.delete(path) }
    end
    log = "# Changelog\n\n## #{candidate.tag || 'Unreleased'}\n\n#{candidate.notes}\n"
    log += "\n#{history}" unless history.empty?
    File.write('CHANGELOG.md', log)
    verify(candidate.tag) if candidate.tag
  end

  def tree(candidate)
    prepare(candidate)
    git('add', '--update')
    git('add', '--', 'CHANGELOG.md')
    git('write-tree')
  end

  def verify(tag)
    raise 'Tag and package version mismatch' unless tag == "v#{current_version}"
    raise 'Release has pending changesets' unless changes.empty?
    raise 'Invalid CHANGELOG.md' if File.symlink?('CHANGELOG.md')
    prefix = "# Changelog\n\n## #{tag}\n\n"
    log = File.read('CHANGELOG.md')
    raise 'Release and changelog version mismatch' unless log.start_with?(prefix)
    notes = log.delete_prefix(prefix).split(/^## /, 2).first.to_s.strip
    raise 'Missing release notes' if notes.empty?
    notes
  end

  def cli(args)
    action, value = args
    case action
    when 'check'
      return unless args.size == 1
      current_version
      puts "Validated #{changes.size} pending changeset(s)."
    when 'preview', 'prepare'
      return if args.size > 2 || (value && !BUMPS.include?(value))
      candidate = plan(value)
      if action == 'prepare'
        prepare(candidate)
      elsif candidate
        puts "## #{candidate.tag || 'Unreleased'}\n\n#{candidate.notes}"
      else
        puts 'No pending changesets.'
      end
    when 'verify', 'notes'
      return unless args.size == 2
      notes = verify(value)
      puts notes if action == 'notes'
    when 'sync', 'publication'
      return unless args.size == 1
      require_relative 'github'
      ReleaseWorkflow.new.public_send(action)
    else
      return
    end
    true
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    abort 'Expected check, preview [patch|minor|major], prepare [bump], verify TAG, notes TAG, sync or publication' unless Release.cli(ARGV)
  rescue StandardError => e
    abort e.message
  end
end
