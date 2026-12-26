# A library workspace with optional tools and isolated consumers.
check_workspace() (
    set -eu
    mkdir "$tmp/structured" && cd "$tmp/structured"
    cp -R "$tmp/text-tools/pkg" .
    "$blood" new --lib pkg/alpha-testkit >/dev/null
    "$blood" new pkg/bdev >/dev/null
    "$blood" new pkg/bdev/bench >/dev/null
    "$blood" new pkg/bdev/consumer/aaa >/dev/null
    "$blood" new examples/abc >/dev/null
    printf '\nnamespace_marker_invalid\n' >>pkg/bdev/consumer/aaa/main.blood
    cp -R . "$tmp/structured-cli"
    "$blood" new --lib pkg/text-tools/zulu >/dev/null
    adopt || { cat "$tmp/log"; fail 'adopt structured library'; }
    grep -q 'pkg/text-tools/zulu' workspace.blood || fail 'lost nested product package'
    grep -q 'project_name: text-tools' .copier-answers.yml || fail 'tool or testkit chosen as product'
    grep -q 'project_type: library' .copier-answers.yml || fail 'library classified as CLI'
    git check-ignore -q plans/review/data.txt || fail 'plans artifacts visible'
    mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'isolated consumer or example entered gate'; }
    "$blood" new --lib pkg/text-tools/nested >/dev/null
    if mise run layout >"$tmp/log" 2>&1; then fail 'nested library silently skipped'; fi
    grep -q 'pkg/text-tools/nested' "$tmp/log" || fail 'missing nested library not identified'
    echo 'Workspace { members: ["pkg/*", "pkg/text-tools/**", "pkg/bdev/bench"] }' >workspace.blood
    mise run layout >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'scoped recursive glob'; }
    cd "$tmp/structured-cli"
    cp -R "$tmp/hello-tools/pkg/hello-tools" pkg/
    cat >workspace.blood <<'W'
Workspace {
    members: [
        "pkg/*", // keep the consumer isolated
        "pkg/bdev/bench"
    ]
}
W
    "$blood" new scratch/aaa >/dev/null
    echo '/scratch/' >.gitignore
    cp workspace.blood "$tmp/original"
    adopt || { cat "$tmp/log"; fail 'adopt structured CLI'; }
    cmp workspace.blood "$tmp/original" || fail 'overwrote workspace'
    grep -q 'project_name: hello-tools' .copier-answers.yml || fail 'wrong primary CLI'
    mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'structured CLI gate'; }
    test -x dist/hello-tools || fail 'wrong build target'
    echo 'Workspace { members: ["pkg/*", "pkg/bdev/bench", "examples/*"] }' >workspace.blood
    if mise run layout >"$tmp/log" 2>&1; then fail 'example became a workspace member outside pkg/'; fi
    echo 'Workspace { members: ["pkg/**"] }' >workspace.blood
    if mise run layout >"$tmp/log" 2>&1; then fail 'consumer included by recursive glob'; fi
    echo 'ok: workspace tools and isolated fixtures'
)

check_adoption_edges() (
    set -eu
    mkdir "$tmp/fixtures-only" && cd "$tmp/fixtures-only"
    "$blood" new pkg/bdev/consumer/sample >/dev/null
    if adopt; then fail 'fixture-only tree received a starter project'; fi
    grep -q 'No primary package' "$tmp/log" || fail 'missing product not explained'
    test "$(ls -A)" = pkg || fail 'fixture-only setup wrote files'

    mkdir "$tmp/product" && cd "$tmp/product"
    cp -R "$tmp/text-tools/pkg" .
    "$blood" new pkg/text-tools/scratch/aaa >/dev/null
    echo '/pkg/text-tools/scratch/' >.gitignore
    cp -R . "$tmp/no-git"
    (cd "$tmp/no-git" && adopt && grep -q 'project_name: text-tools' .copier-answers.yml) ||
        fail 'ignored CLI was selected before git init'
    git init -q -b main
    commit . 'feat: product library'
    adopt || { cat "$tmp/log"; fail 'adopt with ignored CLI'; }
    grep -q 'project_name: text-tools' .copier-answers.yml || fail 'ignored CLI was selected'
    if grep -q scratch workspace.blood; then fail 'ignored CLI in workspace'; fi
    commit . 'chore: adopt template'
    git clone -q . "$tmp/clean-product"
    cd "$tmp/clean-product"
    test ! -e pkg/bdev || fail 'bdev should be optional'
    mise run gate >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'gate in clean clone'; }

    "$blood" new --lib pkg/text-tools/tea >/dev/null
    mv pkg/text-tools/tea pkg/text-tools/čaj
    git add pkg
    git config core.quotePath true
    if mise run layout >"$tmp/log" 2>&1; then fail 'layout missed a Unicode package'; fi
    grep -q 'pkg/text-tools/čaj/package.blood' "$tmp/log" || fail 'missing Unicode path in layout error'
    echo 'Workspace { members: ["pkg/*", "pkg/text-tools/čaj"] }' >workspace.blood
    mise run layout >"$tmp/log" 2>&1 || { cat "$tmp/log"; fail 'listed Unicode package'; }
    echo 'ok: fixture-only trees, ignored CLIs, clean clones and Unicode package paths'
)
