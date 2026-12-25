# frozen_string_literal: true

# ruby tests/release.rb GENERATED_PROJECT
# A private Git repository and simulated GitHub requests. Never touches the
# supplied checkout, the network, gh or the caller's GitHub credentials.
require 'fileutils'
require 'tmpdir'

project = File.expand_path(ARGV.fetch(0))
require File.join(project, '.github/release/release')
require File.join(project, '.github/release/github')
ENV.update('GIT_CONFIG_GLOBAL' => '/dev/null', 'GIT_CONFIG_NOSYSTEM' => '1',
           'GIT_AUTHOR_NAME' => 'Fixture', 'GIT_AUTHOR_EMAIL' => 'fixture@example.invalid',
           'GIT_COMMITTER_NAME' => 'Fixture', 'GIT_COMMITTER_EMAIL' => 'fixture@example.invalid',
           'GITHUB_REPOSITORY' => 'org/sample', 'GITHUB_EVENT_NAME' => 'push',
           'GITHUB_REF' => 'refs/heads/trunk')

def git(*args)
  Release.git(*args)
end

def assert(value, reason)
  raise reason unless value
end

def rejects(pattern)
  yield
rescue StandardError => e
  raise unless pattern.match?(e.message)
else
  raise "Expected failure matching #{pattern.inspect}"
end

def snapshot(message)
  git('add', '--all')
  git('commit', '-qm', message)
  git('rev-parse', 'HEAD')
end

def connection(*nodes)
  { 'nodes' => nodes, 'totalCount' => nodes.size }
end

def writers(sha, *logins, parents: 1)
  authors = logins.map { |login| { 'user' => login && { 'login' => login } } }
  { 'oid' => sha, 'authors' => connection(*authors), 'parents' => { 'totalCount' => parents },
    'associatedPullRequests' => connection }
end

def source_pr(files, commits)
  { 'merged' => true, 'baseRefName' => 'trunk', 'repository' => { 'nameWithOwner' => 'org/sample' },
    'headRefOid' => commits.last['oid'],
    'files' => connection(*files.map { |path| { 'changeType' => 'ADDED', 'path' => path } }),
    'commits' => connection(*commits.map { |commit| { 'commit' => commit } }) }
end

class GitHubFixture < ReleaseAPI
  attr_reader :pr, :labels, :events, :statuses, :sources, :queries
  attr_accessor :permission, :before_read, :before_push, :delayed_merge

  def initialize
    @permission = 'write'
    @labels, @events = [], []
    @statuses = Hash.new { |hash, key| hash[key] = [] }
    @sources, @queries = {}, []
    @number = 0
  end

  def graphql(document, variables)
    key = [variables[:oid], variables[:path]]
    @queries << key
    response = @sources[key]
    raise 'Unavailable author API' if response == :unavailable
    response
  end

  def label(name, assign = true)
    label = { 'name' => "release:#{name}" }
    assign ? @pr['labels'].push(label) : @pr['labels'].delete(label)
    @events << { 'event' => assign ? 'labeled' : 'unlabeled', 'label' => label,
                 'actor' => { 'login' => 'sam', 'type' => 'User' }, 'id' => @events.size + 1,
                 'created_at' => '2026-03-01T10:00:00Z' }
  end

  def list(path)
    case path
    when 'labels' then @labels
    when %r{\Aissues/\d+/events\z} then @events
    when /\Apulls\?/ then @pr && @pr['state'] == 'open' ? [@pr] : []
    when 'git/matching-refs/heads/release/next'
      @before_read.call if @before_read
      @tip ? [{ 'ref' => 'refs/heads/release/next', 'object' => { 'sha' => @tip } }] : []
    when %r{\Acommits/([a-f0-9]+)/statuses\z} then @statuses[Regexp.last_match(1)]
    when %r{\Acommits/[a-f0-9]+/pulls\z}
      if @delayed_merge
        @delayed_merge = false
        return []
      end
      [@pr].compact
    else raise "Unexpected list: #{path}"
    end
  end

  def push(ref, expected, sha)
    assert(git('remote', 'get-url', 'origin') == '.', 'Test refuses any external remote')
    @before_push.call if @before_push
    super
    @tip = sha
    @pr['head']['sha'] = @tip if @pr && @pr['state'] == 'open'
  end

  def request(method, path, input = {})
    data = JSON.parse(JSON.generate(input))
    case "#{method} #{path}"
    when 'POST labels' then @labels << data
    when 'GET collaborators/sam/permission' then { 'permission' => @permission }
    when 'GET git/ref/heads/trunk' then { 'object' => { 'sha' => git('rev-parse', 'trunk') } }
    when %r{\AGET git/commits/([a-f0-9]+)\z}
      sha = Regexp.last_match(1)
      { 'tree' => { 'sha' => git('rev-parse', "#{sha}^{tree}") },
        'parents' => [{ 'sha' => git('rev-parse', "#{sha}^1") }], 'message' => git('show', '-s', '--format=%B', sha).strip }
    when 'POST pulls'
      @number += 1
      @events.clear
      @pr = data.merge('number' => @number, 'labels' => [], 'state' => 'open',
                       'user' => { 'login' => 'github-actions[bot]' }, 'base' => { 'ref' => data['base'] },
                       'head' => { 'ref' => data['head'], 'repo' => { 'full_name' => 'org/sample' }, 'sha' => @tip })
    when %r{\AGET pulls/\d+\z} then @pr
    when %r{\APATCH pulls/\d+\z} then @pr.merge!(data)
    when %r{\APOST statuses/([a-f0-9]+)\z}
      @statuses[Regexp.last_match(1)].unshift(data.merge('creator' => { 'login' => 'github-actions[bot]' },
                                                       'created_at' => '2026-03-01T10:01:00Z'))
    else raise "Unexpected API request: #{method} #{path}"
    end
  end

  def run(action = :sync, delivery = {})
    event = delivery.merge('repository' => { 'default_branch' => 'trunk' })
    ENV['GITHUB_SHA'] = git('rev-parse', 'HEAD')
    File.write(ENV.fetch('GITHUB_OUTPUT'), '')
    ReleaseWorkflow.new(self, event).public_send(action)
  ensure
    git('restore', '--source=HEAD', '--staged', '--worktree', '--', '.') if action == :sync
  end

  def check(title, state, delivery = {})
    run(:sync, delivery)
    assert(@pr['title'] == title, "Expected #{title}, got #{@pr['title']}")
    status = @statuses.fetch(@pr['head']['sha']).first
    assert(status['context'] == 'release-selection' && status['state'] == state, 'Wrong status on release head')
    assert(@statuses[git('rev-parse', 'HEAD')].empty?, 'Status accidentally posted to the default branch')
    git('show', 'release/next:CHANGELOG.md')
  end
end

Dir.mktmpdir('release-flow') do |dir|
  ENV['GITHUB_OUTPUT'] = File.join(dir, 'output')
  ENV['RUNNER_TEMP'] = dir
  work = File.join(dir, 'checkout')
  FileUtils.mkdir_p(File.join(work, '.changesets'))
  Dir.chdir(project) do
    Dir.glob('{.changesets/README.md,package.blood,version.txt,pkg/*/package.blood,apps/*/package.blood,Cargo.toml,crates/*/Cargo.toml,Cargo.lock}').each do |path|
      FileUtils.mkdir_p(File.join(work, File.dirname(path)))
      FileUtils.cp(path, File.join(work, path))
    end
  end
  Dir.chdir(work) do
    git('init', '-q', '-b', 'trunk')
    git('remote', 'add', 'origin', '.')
    snapshot('Initial project')
    api = GitHubFixture.new
    api.run
    assert(!api.pr && api.labels.size == 3, 'A release requires pending changes')
    api.run(:publication)
    assert(File.read(ENV['GITHUB_OUTPUT']) == "created=false\n", 'Ordinary push must not publish')
    File.write('CHANGELOG.md', "# Changelog\n")
    File.open('.changesets/README.md', 'a') { |f| f.puts 'Explain the change.' }
    snapshot('Clarify the changelog and changeset format')
    api.run(:publication)
    assert(File.read(ENV['GITHUB_OUTPUT']) == "created=false\n", 'Documentation push triggered release detection')
    file = '.changesets/export.md'
    File.write(file, "---\ntype: feature\nbreaking: false\nbump: patch\n---\nBad override")
    rejects(/expected type/) { Release.changes }
    File.write(file, "---\ntype: feature\nbreaking: false\n---\n\nExport CSV.\n")
    File.open('CHANGELOG.md', 'a') { |f| f.puts }
    source = snapshot('Export feature')
    people = [writers('a' * 40, 'ana', 'leo', nil, 'ANA', 'invalid@example.invalid'),
              writers('b' * 40, 'merger', parents: 2), writers('c' * 40, 'github-actions[bot]', 'dependabot')]
    api.sources[[source, nil]] = writers(source, 'squasher').merge(
      'associatedPullRequests' => connection(source_pr([file], people))
    )
    line = 'Export CSV. — [@ana](https://github.com/ana), [@leo](https://github.com/leo)'
    assert(Release.plan.notes == "### Features\n\n- Export CSV." && api.queries.empty?, 'Offline preview attempted attribution')
    api.run(:publication)
    assert(File.read(ENV['GITHUB_OUTPUT']) == "created=false\n", 'Adding a fragment triggered release detection')
    git('tag', 'v9.0.0-rc.1')
    assert(api.check('Release', 'failure').include?('## Unreleased'), 'Unselected PR has no version')
    assert(api.pr['body'].end_with?(line), 'Missing linked source authors or leaked identity data')
    assert(!api.pr['body'].match?(/\d+\.\d+\.\d+/), 'Unwanted recommendation')
    api.label('patch')
    api.permission = 'read'
    api.check('Release', 'failure')
    api.permission = 'write'
    original_head = api.pr['head']['sha']
    api.before_push = -> { git('update-ref', 'refs/heads/release/next', 'trunk') }
    rejects(/git failed/) { api.run }
    assert(git('rev-parse', 'release/next') == git('rev-parse', 'trunk'), 'Overwrote a concurrent ref update')
    git('update-ref', 'refs/heads/release/next', original_head)
    api.before_push = nil
    api.check('Release v0.0.1', 'success')
    api.label('major')
    api.check('Release', 'failure')
    api.label('patch', false)
    api.check('Release v1.0.0', 'success')
    api.label('major', false)
    assert(api.check('Release', 'failure').include?('Export CSV.'), 'Label removal lost pending notes')
    assert(git('diff', '--name-only', 'HEAD', 'release/next') == 'CHANGELOG.md', 'Label removal left version edits')
    api.label('minor')
    api.check('Release v0.1.0', 'success')
    old = api.pr['head']['sha']
    api.check('Release v0.1.0', 'success')
    assert(old == api.pr['head']['sha'], 'Unchanged refresh pushed another commit')
    File.write('.changesets/filter.md', "---\ntype: change\nbreaking: true\n---\nUse the new filter.\n")
    File.write(file, File.read(file).sub('Export CSV.', 'Export CSV. Keep column names.'))
    source2 = snapshot('Second change and wording correction')
    api.sources[[source2, nil]] = writers(source2, 'sam', 'helper-bot')
    line = line.sub('Export CSV.', 'Export CSV. Keep column names.')
    delayed = { 'action' => 'labeled', 'number' => 1, 'label' => { 'name' => 'release:patch' },
                'pull_request' => { 'head' => { 'sha' => original_head } } }
    api.before_read = -> { api.label('minor', false); api.label('major') }
    rejects(/Selection changed/) { api.run }
    assert(git('rev-parse', 'release/next') == old, 'Stale label update was pushed')
    api.before_read = nil
    api.check('Release v1.0.0', 'success', delayed)
    api.label('major', false)
    api.label('minor')
    api.before_read = lambda do
      latest = git('commit-tree', 'HEAD^{tree}', '-p', 'HEAD', '-m', 'Concurrent push')
      git('update-ref', 'refs/heads/trunk', latest)
    end
    rejects(/Default branch moved/) { api.run }
    api.before_read = nil
    log = api.check('Release v0.1.0', 'success', delayed)
    api.check('Release v0.1.0', 'success', delayed)
    assert(api.pr['number'] == 1 && old != api.pr['head']['sha'], 'Expected the same updated PR')
    assert(log.include?('### Breaking changes') && log.include?('Export CSV.'), 'Missing changes')
    assert(log.include?(line) && log.include?('Use the new filter. — [@sam](https://github.com/sam)'), 'Wrong source authors')
    message = git('show', '-s', '--format=%B', 'release/next')
    assert(!message.include?('@example.invalid'), 'Email leaked into release snapshot')
    assert(ReleaseCredits.replay([file], 'Managed by release-selection').empty?, 'Expected an empty credit list without attribution metadata')
    paths = Release.changes.keys
    rejects(/Invalid release author/) { ReleaseCredits.replay(paths, message.sub(source, '0' * 40)) }
    rejects(/Invalid release author/) { ReleaseCredits.replay(paths, message.sub('ana', 'malicious](url)')) }
    api.sources.clear
    api.queries.clear
    git('merge', '--no-ff', '-qm', 'Release', 'release/next')
    pr = api.pr
    pr.merge!('state' => 'closed', 'merged_at' => '2026-03-01T10:02:00Z', 'merge_commit_sha' => git('rev-parse', 'HEAD'))
    head = pr['head']['sha']
    pr['head']['sha'] = old
    rejects(/Stale release branch/) { api.run(:publication) }
    pr['head']['sha'] = head
    pr['head']['repo']['full_name'] = 'fork/sample'
    rejects(/same-repository/) { api.run(:publication) }
    pr['head']['repo']['full_name'] = 'org/sample'
    original = pr['labels']
    pr['labels'] = []
    rejects(/exactly one/) { api.run(:publication) }
    pr['labels'] = original + [{ 'name' => 'release:major' }]
    rejects(/exactly one/) { api.run(:publication) }
    pr['labels'] = original
    status = api.statuses[head].shift
    rejects(/matching release-selection/) { api.run(:publication) }
    api.statuses[head].unshift(status)
    git('tag', 'v0.2.0', 'HEAD^1')
    rejects(/differ from the selected release/) { api.run(:publication) }
    git('tag', '-d', 'v0.2.0')
    api.delayed_merge = true
    api.run(:publication)
    evidence = File.read(ENV['GITHUB_OUTPUT'])
    assert(evidence.include?("tag=v0.1.0\n") && evidence.include?("sha=#{pr['merge_commit_sha']}\n") &&
           evidence.include?('created=true'), 'Missing publication proof')
    notes = File.read(File.join(dir, 'release-notes.md'))
    assert(notes.include?('Use the new filter.') && notes.include?(line), 'Missing credited release notes')
    cli = File.join(project, '.github/release/release.rb')
    assert(Release.command('ruby', cli, 'notes', 'v0.1.0') == notes, 'Published CLI notes changed credits')
    assert(api.queries.empty?, 'Publication looked up mutable profiles')
    git('tag', 'v0.1.0')
    rejects(/already exists/) { api.run(:publication) }
    git('tag', '-d', 'v0.1.0')
    api.label('patch')
    api.label('patch', false)
    rejects(/matching release-selection/) { api.run(:publication) }
    api.events.last['created_at'] = '2026-03-01T10:03:00Z'
    rejects(/maintainer/) { api.run(:publication) }
    api.events.pop(2)
    api.label('minor', false)
    api.label('minor')
    rejects(/matching release-selection/) { api.run(:publication) }
    File.write(file, "---\ntype: fix\nbreaking: false\n---\nFix export.\n")
    snapshot('Next cycle')
    # Old PR #1's delayed label event evicts the pending push for cycle #2.
    api.check('Release', 'failure', delayed)
    assert(api.pr['number'] == 2, 'Expected a fresh cycle without stale labels')
    api.label('patch')
    rejects(/previous tag/) { api.run }
    git('tag', 'v0.1.0', pr.fetch('merge_commit_sha'))
    next_log = api.check('Release v0.1.1', 'success', 'action' => 'release-published')
    assert(next_log.include?(line) && next_log.include?("- Fix export.\n"), 'Credits lost or leaked into a reused filename')
    api.check('Release v0.1.1', 'success', delayed)
    ReleasePackage.apply('0.3.4')
    File.write('CHANGELOG.md', "# Changelog\n\n## v0.3.4\n\nPrior release.\n")
    snapshot('Another published baseline')
    git('tag', 'v0.3.4')
    assert(Release::BUMPS.map { |choice| Release.next_tag(choice) } == %w[v0.3.5 v0.4.0 v1.0.0], 'Incorrect tag baseline')
    # One merged PR with two unrelated notes. Attribute the original commits,
    # skipping subsequent editors and the person who merged the branch.
    first, second = %w[.changesets/read.md .changesets/write.md]
    git('switch', '-qc', 'feature')
    File.write(first, "---\ntype: feature\nbreaking: false\n---\nRead data.\n")
    read = snapshot('Add reading')
    File.write(second, "---\ntype: feature\nbreaking: false\n---\nWrite data.\n")
    write = snapshot('Add writing')
    File.open(first, 'a') { |f| f.puts "\n```\nread()\n```" }
    edit = snapshot('Add example to the first note')
    git('switch', '-q', 'trunk')
    git('merge', '--no-ff', '-qm', 'Integrate two changes', 'feature')
    merged = git('rev-parse', 'HEAD')
    people = [writers(read, 'reader', 'pair'), writers(write, 'writer'), writers(edit, 'editor')]
    original = source_pr([first, second], people)
    key = [merged, nil]
    api.sources[key] = writers(merged, 'merger', parents: 2)
    api.sources[key]['associatedPullRequests'] = connection(original)
    { first => read, second => write }.each do |path, sha|
      entry = { 'name' => File.basename(path) }
      addition = { 'oid' => sha, 'file' => entry, 'parents' => connection({ 'file' => nil }) }
      editor = { 'oid' => edit, 'file' => entry, 'parents' => connection({ 'file' => entry }) }
      api.sources[[edit, path]] = { 'oid' => edit, 'history' => connection(editor, addition) }
    end
    api.queries.clear
    log = api.check('Release v0.3.5', 'success')
    assert(api.queries.count(key) == 1, 'Multiple requests for the same merge')
    assert(log.include?("  ```\n\n  [@pair](https://github.com/pair), [@reader](https://github.com/reader)\n"),
           'Incorrect multi-line note credit or broken Markdown code fence')
    assert(log.include?("- Write data. — [@writer](https://github.com/writer)\n"), 'Cross-credited unrelated notes')
    assert(!log.match?(/@editor|@merger/), 'Credited an editor or merger')
    api.sources[key]['associatedPullRequests'] = connection(original, original)
    resolver = -> { ReleaseCredits.new(api, 'org/sample', 'trunk').snapshot([first]) }
    assert(resolver.call.empty?, 'Ambiguous PR association was credited')
    api.sources[key] = writers(merged, 'merger', parents: 2)
    assert(resolver.call.empty?, 'A merge with no associated PR was credited to its merger')
    api.sources[key] = :unavailable
    assert(resolver.call.empty?, 'Missing author metadata must leave plain notes')
    git('merge', '--squash', '-q', 'release/next')
    published = snapshot('Publish via squash without the original message')
    git('update-ref', '-d', 'refs/heads/release/next')
    api.pr.merge!('state' => 'closed', 'merged_at' => '2026-03-01T10:02:00Z', 'merge_commit_sha' => published)
    api.queries.clear
    api.run(:publication)
    assert(api.queries.empty? && File.read(ENV['GITHUB_OUTPUT']).include?('created=true'),
           'Publication depended on the live branch, merged message or mutable profiles')
    puts "Verified versionless PR, label transitions, refresh, merge proof and next cycle for #{File.basename(project)}"
  end
end
