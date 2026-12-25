# frozen_string_literal: true

# Only the trusted refresh job asks GitHub about authors. The release commit
# carries a compact snapshot alongside its reviewed CHANGELOG.md tree.
class ReleaseCredits
  PREFIX = 'Release-Authors: '
  MAX_BYTES = 48_000
  SOURCE = <<~GRAPHQL
    query Source($owner: String!, $name: String!, $oid: GitObjectID!) {
      repository(owner: $owner, name: $name) {
        object(oid: $oid) {
          ... on Commit {
            ...Writers
            associatedPullRequests(first: 1) {
              totalCount
              nodes {
                merged baseRefName headRefOid repository { nameWithOwner }
                files(first: 100) { totalCount nodes { changeType path } }
                commits(first: 100) { totalCount nodes { commit { ...Writers } } }
              }
            }
          }
        }
      }
    }
    fragment Writers on Commit {
      oid
      parents(first: 1) { totalCount }
      authors(first: 25) { totalCount nodes { user { login } } }
    }
  GRAPHQL
  # The head object retains the source history even after a squash merge.
  ADDITION = <<~GRAPHQL
    query Addition($owner: String!, $name: String!, $oid: GitObjectID!, $path: String!) {
      repository(owner: $owner, name: $name) {
        object(oid: $oid) {
          ... on Commit {
            oid
            history(first: 100, path: $path) {
              nodes {
                oid file(path: $path) { name }
                parents(first: 1) { totalCount nodes { file(path: $path) { name } } }
              }
            }
          }
        }
      }
    }
  GRAPHQL

  def self.origins(paths)
    # First-parent additions find the integration commit, ignoring subsequent
    # wording edits and earlier releases that happened to use the same path.
    sources = {}
    sha = nil
    log = Release.git('log', '--first-parent', '--diff-merges=first-parent', '--no-renames',
                      '--diff-filter=A', '--format=%H', '--name-only', 'HEAD', '--', '.changesets/')
    log.each_line(chomp: true) do |line|
      sha = line if /\A[a-f0-9]{40}\z/.match?(line)
      sources[line] ||= sha if paths.include?(line)
      break if sources.size == paths.size
    end
    sources
  end

  def self.profiles(logins)
    logins.select do |login|
      login.is_a?(String) && /\A[a-z0-9](?:[a-z0-9_-]{0,37}[a-z0-9])?\z/i.match?(login) &&
        !/\A(?:ghost|web-flow|github-actions|dependabot|renovate|copilot|bot)\z|[-_]bot\z/i.match?(login)
    end.uniq(&:downcase).sort_by(&:downcase)
  end

  def self.replay(paths, message)
    lines = message.lines.select { |line| line.start_with?(PREFIX) }
    return {} if lines.empty? # No credits, including release PRs prepared before this feature.
    raise 'Invalid release author snapshot' unless lines.one? && lines.first.bytesize <= MAX_BYTES + PREFIX.size + 1
    snapshot = JSON.parse(lines.first.delete_prefix(PREFIX))
    sources = origins(paths)
    valid = snapshot.is_a?(Hash) && snapshot.all? do |path, entry|
      entry.is_a?(Array) && entry.length == 2 && sources.fetch(path, nil) &&
        entry.first == sources[path] && entry.last.is_a?(Array) &&
        !entry.last.empty? && profiles(entry.last) == entry.last
    end
    raise 'Invalid release author snapshot' unless valid
    snapshot
  end

  def initialize(api, repo, base)
    @api, @repo, @base = api, repo, base
    @sources = {}
    @remaining = 50
    @deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 60
  end

  def snapshot(paths)
    return {} unless ENV.fetch('GITHUB_SERVER_URL', 'https://github.com') == 'https://github.com'
    credits = {}
    self.class.origins(paths).each do |path, sha|
      begin
        logins = authors(sha, path)
        next if logins.empty?
        credits[path] = [sha, logins]
        if JSON.generate(credits).bytesize > MAX_BYTES
          credits.delete(path)
          break
        end
      rescue StandardError
        @sources[sha] = nil unless @sources.key?(sha)
        # The query is optional. Never print API responses or identity metadata.
        warn 'GitHub author metadata unavailable. Keeping the affected release note without credits.'
      end
    end
    credits
  end

  private

  def query(document, sha, extra = {})
    return if @remaining <= 0 || Process.clock_gettime(Process::CLOCK_MONOTONIC) >= @deadline
    @remaining -= 1
    owner, name = @repo.split('/')
    commit = @api.graphql(document, { owner: owner, name: name, oid: sha }.merge(extra))
    commit if commit && commit['oid'] == sha
  end

  def complete(connection)
    nodes = connection.fetch('nodes')
    nodes if nodes.size == connection.fetch('totalCount')
  end

  def authors(sha, path)
    @sources[sha] = query(SOURCE, sha) unless @sources.key?(sha)
    source = @sources[sha]
    return [] unless source
    prs = complete(source.fetch('associatedPullRequests'))
    return [] unless prs && prs.size <= 1
    commits = prs.empty? ? [source] : source_commits(prs.first, path)
    people = commits.select { |c| [0, 1].include?(c.dig('parents', 'totalCount')) }
                    .flat_map { |c| complete(c.fetch('authors')) || [] }
    self.class.profiles(people.map { |actor| actor.dig('user', 'login') })
  end

  def source_commits(pr, path)
    return [] unless pr['merged'] && pr['baseRefName'] == @base && pr.dig('repository', 'nameWithOwner') == @repo
    files = complete(pr.fetch('files'))
    nodes = complete(pr.fetch('commits'))
    return [] unless files && nodes
    notes = files.select do |file|
      file['changeType'] == 'ADDED' && %r{\A\.changesets/(?!README\.md\z)[^/]+\.md\z}.match?(file['path'])
    end
    return [] unless notes.any? { |file| file['path'] == path }
    commits = nodes.map { |node| node.fetch('commit') }
    return commits if notes.one?

    # Multiple notes can describe unrelated work. Match the single commit
    # where this file exists and its parent lacks it, never a later editor.
    head = query(ADDITION, pr.fetch('headRefOid'), path: path)
    return [] unless head
    added = head.fetch('history').fetch('nodes').select do |commit|
      parents = complete(commit.fetch('parents'))
      commit['file'] && parents && parents.all? { |p| p.fetch('file').nil? }
    end
    matches = commits.select { |c| added.any? { |entry| entry['oid'] == c['oid'] } }
    matches.one? ? matches : []
  end
end
