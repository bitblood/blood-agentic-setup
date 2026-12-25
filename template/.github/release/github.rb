# frozen_string_literal: true

require 'json'
require 'tmpdir'
require 'uri'
require_relative 'credits'

# The GitHub CLI reads its token from GH_TOKEN. Keep every request on this repo.
class ReleaseAPI
  # Require the remote branch to still point to the exact commit we saw.
  # An empty expected SHA means the ref must not exist yet.
  def push(ref, expected, sha)
    Release.git('-c', 'credential.helper=', '-c', 'credential.helper=!gh auth git-credential',
                'push', "--force-with-lease=#{ref}:#{expected}", 'origin', "#{sha}:#{ref}")
  end

  def request(method, path, data = nil)
    args = ['gh', 'api', '--method', method, "repos/#{ENV.fetch('GITHUB_REPOSITORY')}/#{path}"]
    args += ['--input', '-'] if data
    JSON.parse(Release.command(*args, input: data ? JSON.generate(data) : ''))
  end

  def graphql(query, variables)
    # Only the Ubuntu release-selection job uses this optional lookup.
    input = JSON.generate(query: query, variables: variables)
    result = JSON.parse(Release.command('timeout', '10s', 'gh', 'api', 'graphql', '--input', '-', input: input))
    result.dig('data', 'repository', 'object') unless result['errors']
  end

  def list(path)
    items = []
    page = 1
    loop do
      sep = path.include?('?') ? '&' : '?'
      batch = request('GET', "#{path}#{sep}per_page=100&page=#{page}")
      items.concat(batch)
      break if batch.size < 100
      page += 1
    end
    items
  end
end

class ReleaseWorkflow
  BRANCH = 'release/next'
  BOT = 'github-actions[bot]'
  STATUS = 'release-selection'
  MARKER = 'Managed by release-selection'
  PROMPT = 'Choose exactly one release:patch, release:minor or release:major label'
  OPTIONS = Release::BUMPS.map { |b| "release:#{b}" }.freeze
  Choice = Struct.new(:kind, :event_id, :error)

  def initialize(api = ReleaseAPI.new, event = JSON.parse(File.read(ENV.fetch('GITHUB_EVENT_PATH'))))
    @api = api
    @repo = ENV.fetch('GITHUB_REPOSITORY')
    @base = event.fetch('repository').fetch('default_branch')
    @head = Release.git('rev-parse', 'HEAD')
    raise 'Reserved branch cannot be the default' if @base == BRANCH
  end

  def assert_origin(pr)
    valid = pr.dig('head', 'repo', 'full_name') == @repo && pr.dig('head', 'ref') == BRANCH &&
            pr.dig('base', 'ref') == @base && pr.dig('user', 'login') == BOT
    raise 'Expected a same-repository release PR opened by GitHub Actions' unless valid
    pr
  end

  def open_pr
    query = URI.encode_www_form(state: 'open', head: "#{@repo.split('/').first}:#{BRANCH}", base: @base)
    list = @api.list("pulls?#{query}")
    raise 'Multiple open release PRs' if list.length > 1
    list.first && assert_origin(list.first)
  end

  def ensure_labels
    names = @api.list('labels').map { |l| l.fetch('name') }
    (OPTIONS - names).each do |label|
      @api.request('POST', 'labels', name: label, color: '5353c9',
                   description: "Choose a #{label.split(':').last} version bump for this release")
    end
  end

  # A user with triage access can label a PR. Verify the last assignment of
  # this exact label, including after a refresh triggered by an unrelated push.
  def choice(pr)
    labels = pr.fetch('labels').map { |l| l.fetch('name') }.grep(/\Arelease:/i)
    return Choice.new(nil, nil, PROMPT) unless labels.size == 1 && OPTIONS.include?(labels.first)
    events = @api.list("issues/#{pr.fetch('number')}/events").select do |e|
      %w[labeled unlabeled].include?(e['event']) && /\Arelease:/i.match?(e.dig('label', 'name'))
    end.sort_by { |e| [e.fetch('created_at'), e.fetch('id')] }
    event = events.reverse.find { |e| e.dig('label', 'name') == labels.first }
    valid = event && event['event'] == 'labeled' && event.dig('actor', 'type') == 'User' &&
            (!pr['merged_at'] || events.last.fetch('created_at') <= pr['merged_at'])
    if valid
      login = URI.encode_www_form_component(event.fetch('actor').fetch('login'))
      permission = @api.request('GET', "collaborators/#{login}/permission").fetch('permission')
      valid = %w[admin write].include?(permission)
    end
    return Choice.new(nil, nil, 'A maintainer with write access must apply the release label') unless valid
    # Bind approval to the latest transition of *any* release label. Removing
    # a conflicting label after the merge must never restore an old approval.
    Choice.new(labels.first.split(':').last, events.last.fetch('id'), nil)
  end

  def status(sha, state, description)
    @api.request('POST', "statuses/#{sha}", state: state, context: STATUS, description: description)
  end

  def approval(choice, tag)
    "release:#{choice.kind} => #{tag} (label event #{choice.event_id})"
  end

  def assert_base
    raise 'Default branch moved. Refresh from the latest base.' unless
      @api.request('GET', "git/ref/heads/#{@base}").dig('object', 'sha') == @head
  end

  # Build a commit from the trusted default-branch checkout only. Never fetch
  # code from the PR, run a PR script, or copy unrelated files into the tree.
  def update_branch(tree, title, pr, selected, credits)
    ref = "heads/#{BRANCH}"
    existing = @api.list("git/matching-refs/#{ref}").find { |r| r['ref'] == "refs/#{ref}" }
    old = existing && existing.fetch('object').fetch('sha')
    raise 'Release branch moved' if pr && old != pr.dig('head', 'sha')
    if old
      tip = @api.request('GET', "git/commits/#{old}")
      raise "Reserved branch #{BRANCH} contains manual changes" unless tip.fetch('message').strip.end_with?(MARKER)
      return old if tip.dig('tree', 'sha') == tree && tip.fetch('parents').map { |p| p['sha'] } == [@head]
    end
    message = "chore: #{title}\n\n"
    message += "#{ReleaseCredits::PREFIX}#{JSON.generate(credits)}\n\n" unless credits.empty?
    sha = Release.git('-c', "user.name=#{BOT}", '-c', "user.email=41898282+#{BOT}@users.noreply.github.com",
                      'commit-tree', tree, '-p', @head, '-m', message + MARKER)
    pr ? assert_fresh(pr, old, selected) : assert_base
    @api.push("refs/#{ref}", old, sha)
    sha
  end

  # GitHub can briefly return the old head after a ref update.
  def assert_fresh(pr, head, selected)
    5.times do |attempt|
      sleep 1 if attempt.positive?
      fresh = assert_origin(@api.request('GET', "pulls/#{pr.fetch('number')}"))
      raise 'PR closed during refresh' unless fresh['state'] == 'open'
      next unless fresh.dig('head', 'sha') == head
      raise 'Selection changed during refresh' unless choice(fresh) == selected
      assert_base
      return
    end
    raise 'Release head changed during refresh'
  end

  def sync
    # GitHub can replace a pending run or start an older delivery last.
    # Even a delayed event for an earlier PR must reconcile the current one.
    ensure_labels
    pr = open_pr
    previous = pr && pr.dig('head', 'sha')
    status(previous, 'pending', 'Checking the latest release selection') if previous
    selected = pr ? choice(pr) : Choice.new(nil, nil, PROMPT)
    candidate = Release.plan(selected.kind) { |paths| ReleaseCredits.new(@api, @repo, @base).snapshot(paths) }
    unless candidate
      if pr
        assert_base
        status(previous, 'failure', 'No pending changesets')
        @api.request('PATCH', "pulls/#{pr.fetch('number')}", state: 'closed')
      end
      return
    end
    title = candidate.tag ? "Release #{candidate.tag}" : 'Release'
    summary = selected.error || "Selected `release:#{selected.kind}` for **#{candidate.tag}**"
    notes = candidate.notes.length > 60_000 ? 'See CHANGELOG.md for the full release notes.' : candidate.notes
    body = "#{summary}.\n\nEdit the label to change the selection. The workflow regenerates this PR.\n\n#{notes}"
    tree = Release.tree(candidate)
    head = update_branch(tree, title, pr, selected, candidate.credits)
    if pr
      @api.request('PATCH', "pulls/#{pr.fetch('number')}", title: title, body: body) unless
        pr['title'] == title && pr['body'] == body
    else
      pr = @api.request('POST', 'pulls', title: title, body: body, head: BRANCH, base: @base)
    end
    # Bot pushes may not trigger a workflow. Set the status directly on the
    # generated head, after re-reading both the base and the current labels.
    assert_fresh(pr, head, selected)
    if selected.error
      status(head, 'failure', selected.error)
    else
      status(head, 'success', approval(selected, candidate.tag))
    end
  rescue StandardError => e
    reason = e.is_a?(Release::AwaitingTag) ? e.message : 'Refresh failed. Check the release workflow.'
    status(head || previous, 'failure', reason) if head || previous
    raise
  end

  def output(key, value)
    File.open(ENV.fetch('GITHUB_OUTPUT'), 'a') { |file| file.puts "#{key}=#{value}" }
  end

  def merged_release
    # The association can briefly lag behind the push. Only release-shaped
    # commits (changelog update plus consumed fragments) need this retry.
    files = Release.git('diff-tree', '--diff-merges=first-parent', '-r', '--no-commit-id', '--no-renames',
                        '--name-status', 'HEAD', '--', 'CHANGELOG.md', ':(glob).changesets/*.md',
                        ':(exclude).changesets/README.md')
    expected = files.match?(/^[AM]\tCHANGELOG\.md$/) && files.match?(%r{^D\t\.changesets/})
    4.times do |attempt|
      sleep attempt if attempt.positive?
      prs = @api.list("commits/#{@head}/pulls").select do |pr|
        pr['merge_commit_sha'] == @head && pr.dig('head', 'ref') == BRANCH && pr.dig('base', 'ref') == @base
      end
      raise 'Ambiguous release PR' if prs.size > 1
      return assert_origin(@api.request('GET', "pulls/#{prs.first.fetch('number')}")) if prs.first
      return unless expected
    end
    raise 'No matching merged release PR yet. Inspect the merge and rerun the original CI workflow.'
  end

  # A validated push is necessary, but ordinary merges must never publish.
  # Recompute the entire tree from the first parent so stale or edited PRs
  # cannot ship, even if branch protection has been disabled.
  def publication
    raise 'Expected the checked-out default-branch push' unless
      ENV['GITHUB_EVENT_NAME'] == 'push' && ENV['GITHUB_REF'] == "refs/heads/#{@base}" && ENV['GITHUB_SHA'] == @head
    pr = merged_release
    return output('created', false) unless pr
    raise 'Expected a merged release PR' unless pr['merged_at'] && pr['merge_commit_sha'] == @head
    selected = choice(pr)
    raise selected.error if selected.error
    head = pr.fetch('head').fetch('sha')
    tip = @api.request('GET', "git/commits/#{head}")
    base = Release.git('rev-parse', 'HEAD^1')
    tree = Release.git('rev-parse', 'HEAD^{tree}')
    raise 'Stale release branch or unexpected merge changes' unless
      tip.fetch('parents').map { |p| p['sha'] } == [base] && tip.dig('tree', 'sha') == tree &&
      tip.fetch('message').strip.end_with?(MARKER)
    tag = "v#{Release.current_version}"
    raise "Tag #{tag} already exists" unless Release.git('tag', '--list', tag).empty?
    confirmed = @api.list("commits/#{head}/statuses").find { |s| s['context'] == STATUS }
    raise 'Missing matching release-selection status' unless
      confirmed && confirmed['state'] == 'success' && confirmed.dig('creator', 'login') == BOT &&
      confirmed['description'] == approval(selected, tag) && confirmed.fetch('created_at') <= pr['merged_at']
    notes = Release.verify(tag)
    Dir.mktmpdir('verify-release') do |dir|
      Release.git('clone', '--quiet', '--shared', '--no-checkout', '.', dir)
      Dir.chdir(dir) do
        Release.git('checkout', '--quiet', '--detach', base)
        expected = Release.plan(selected.kind) { |paths| ReleaseCredits.replay(paths, tip.fetch('message')) }
        raise 'Merged files differ from the selected release' unless expected && expected.tag == tag && Release.tree(expected) == tree
      end
    end
    file = File.join(ENV.fetch('RUNNER_TEMP'), 'release-notes.md')
    File.write(file, "#{notes}\n")
    output('tag', tag)
    output('version', tag.delete_prefix('v'))
    output('sha', @head)
    output('notes', file)
    output('created', true)
  end
end
