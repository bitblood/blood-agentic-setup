# Check the rendered project. Shared skills use two plain front matter fields.
check_skills() {
    local file name stub link
    for file in .agents/skills/bb-*/; do
        file=${file}SKILL.md
        name=$(basename "$(dirname "$file")")
        stub=.claude/skills/$name/SKILL.md
        awk -v name="$name" '
            NR == 1 && $0 == "---" { ok++ }
            NR == 2 && $0 == "name: " name { ok++ }
            NR == 3 && /^description: [^[:space:]]/ && substr($0,14) !~ /: |[[:space:]]#/ { ok++ }
            NR == 4 && $0 == "---" { ok++ }
            END { exit ok != 4 }
        ' "$file" || fail "invalid metadata in $file"
        cmp <(head -4 "$file") <(head -4 "$stub") && grep -Fqx "Read and follow \`$file\`." "$stub" ||
            fail "wrong Claude reference for $file"
        grep -Fq "\`$file\`" AGENTS.md || fail "unregistered skill $file"
        while IFS= read -r link; do
            test -f "$(dirname "$file")/$link" || fail "$file links to missing $link"
        done < <(grep -Eo '\]\([^)]+\)' "$file" | sed -E 's/^\]\(//;s/\)$//;s/#.*$//;/^$/d; /^[a-z]+:/d' || true)
    done
    for stub in .claude/skills/bb-*/; do
        test -f ".agents/skills/$(basename "$stub")/SKILL.md" || fail "$stub points nowhere"
    done
    while IFS= read -r file; do
        test -f "$file" || fail "AGENTS.md lists missing $file"
    done < <(grep -Eo '\.agents/skills/bb-[a-z-]+/SKILL.md' AGENTS.md)
}
