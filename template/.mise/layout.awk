# Read members, ignoring comments and other workspace fields.
FILENAME == "workspace.blood" {
    while (match($0, /\/\/.*|"[^"]*"|[a-z_]+|[][]/)) {
        token = substr($0, RSTART, RLENGTH)
        $0 = substr($0, RSTART + RLENGTH)
        if (token ~ /^\/\//) break
        if (token == "members") reading = 1
        if (reading && token == "]") { reading = 0; break }
        if (reading && token ~ /^"/) {
            path = substr(token, 2, length(token)-2)
            sub(/^\.\//, "", path)
            sub(/\/$/, "", path)
            members[path] = 1
        }
    }
    next
}
function included(path, parent) {
    if (path in members || "**" in members) return 1
    parent = path
    if (!sub(/\/[^\/]+$/, "", parent)) return ("*" in members)
    if (parent "/*" in members) return 1
    do {
        if (parent "/**" in members) return 1
    } while (sub(/\/[^\/]+$/, "", parent))
    return 0
}
function reject(reason) {
    print $0 " " reason
    failed = 1
}
{
    path = $0
    sub(/\/package\.blood$/, "", path)
    if (path ~ /^examples\// || path ~ /^pkg\/bdev\/(consumer|emulators|live)(\/|$)/) {
        if (included(path)) reject("must be isolated from workspace.blood")
    } else if (path !~ /^pkg\//) {
        reject("is outside pkg/")
    } else if (!included(path)) {
        reject("is missing from workspace.blood members")
    }
}
END { exit failed }
