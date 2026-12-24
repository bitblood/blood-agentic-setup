// Feed a rendered project's actual release config to the pinned release engine.
// Model only GitHub's read APIs. No token, network or repository writes.
const assert = require("node:assert/strict")
const fs = require("node:fs")
const { execFileSync } = require("node:child_process")
const { tmpdir } = require("node:os")
const { join } = require("node:path")
const { Manifest, VERSION, setLogger } = require("release-please")

assert.equal(VERSION, "17.13.1")
const quiet = () => {}
setLogger({ info: quiet, warn: quiet, debug: quiet, error: console.error, trace: quiet })

async function test(project) {
  const local = file => fs.readFileSync(join(project, file), "utf8")
  const config = JSON.parse(local("release-please-config.json"))
  const manifest = ".release-please-manifest.json"
  const pkg = config.packages["."]["extra-files"][0].path
  assert.match(pkg, /^(pkg\/[a-z][a-z0-9_-]*\/)?package\.blood$/)
  const files = {
    "release-please-config.json": JSON.stringify(config),
    [manifest]: local(manifest),
    [pkg]: local(pkg),
    "version.txt": local("version.txt"),
  }
  const commits = [], releases = [], merged = []
  const github = {
    repository: { owner: "fixture", repo: "project", defaultBranch: "trunk" },
    getFileJson: file => JSON.parse(files[file]),
    tagIterator: () => [],
    releaseIterator: () => releases,
    mergeCommitIterator: () => commits,
    pullRequestIterator: (_branch, state) => state === "MERGED" ? merged : [],
  }
  const build = () => Manifest.fromManifest(github, "trunk")
  let counter = 0
  function commit(message, file = pkg) {
    const sha = (++counter).toString(16).padStart(40, "a")
    commits.unshift({ sha, message, files: [file] })
    return sha
  }
  const contributorEdit = () => commit("chore(contributors): refresh credits", "CONTRIBUTORS.md")
  const work = fs.mkdtempSync(join(tmpdir(), "blood-release-"))
  async function check(version, message) {
    contributorEdit()
    assert.deepEqual(await (await build()).buildPullRequests(), [])
    commit(message)
    const prs = await (await build()).buildPullRequests()
    assert.equal(prs.length, 1)
    const [pr] = prs
    assert.equal(pr.version.toString(), version)
    for (const { path, updater } of pr.updates) {
      files[path] = updater.updateContent(files[path])
    }
    assert.equal(files[pkg], local(pkg).replace('version: "0.1.0"', 'version: "' + version + '"'))
    assert.equal(files["version.txt"].trim(), version)
    assert.equal(JSON.parse(files[manifest])["."], version)
    assert.doesNotMatch(files["CHANGELOG.md"], /refresh credits/)
    const sha = commit(pr.title.toString())
    merged.push({
      title: pr.title.toString(), body: pr.body.toString(), labels: pr.labels,
      number: counter, headBranchName: pr.headRefName, baseBranchName: "trunk",
      sha, files: pr.updates.map(u => u.path),
    })
    const candidates = await (await build()).buildReleases()
    assert.equal(candidates.length, 1)
    const [candidate] = candidates
    const tagName = "v" + version
    assert.equal(candidate.tag.toString(), tagName)
    assert.equal(candidate.sha, sha)
    assert.equal(candidate.draft, true)
    assert.match(candidate.notes, /fixture\/project/)
    releases.unshift({ tagName, sha, notes: candidate.notes })
    merged.length = 0
    fs.mkdirSync(join(work, pkg, ".."), { recursive: true })
    for (const file of [pkg, manifest, "version.txt", "CHANGELOG.md", "release-please-config.json"]) {
      fs.writeFileSync(join(work, file), files[file])
    }
    execFileSync("bash", [join(project, ".mise/tasks/release/preview"), "--verify", tagName], { cwd: work })
  }
  try {
    await check("0.1.0", "feat: launch")
    await check("0.1.1", "feat: add greeting")
    await check("0.1.2", "fix: parse correctly")
    await check("0.1.3", "perf: reduce copying")
    await check("0.2.0", "feat!: require a name\n\nBREAKING CHANGE: pass a name")
    assert.match(files["CHANGELOG.md"], /pass a name/)
    console.log("Verified " + pkg + " through v0.2.0 including contributor-only commits.")
  } finally {
    fs.rmSync(work, { recursive: true, force: true })
  }
}

async function main() {
  assert(process.argv.length > 2)
  for (const project of process.argv.slice(2)) await test(project)
}
main().catch(error => { console.error(error); process.exitCode = 1 })
