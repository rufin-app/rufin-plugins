#!/usr/bin/env python3
"""The catalog of Rufin's plugin repository, and the checks a pull request gets.

    ci/catalog.py build OUT
        Writes OUT/index.json: every plugin in plugins/, with its files at the commit its entry
        names copied from its author's repository to OUT/<id>/<commit>/, so Rufin downloads
        them from where this catalog is served whatever git host the author uses. Rewrites the table of plugins in README.md, between
        its <!-- plugins --> and <!-- /plugins --> lines, from what it listed.

    ci/catalog.py check BASE HEAD OUT PREVIEW
        Checks what the commit HEAD changes in plugins/ against BASE, both commits of this
        repository read as data. Writes OUT/index.json, a catalog of the plugins it adds or
        changes, with their files, and beside OUT comment.md, what the pull request is told, and
        title.txt, the title it gets (OUT is published whole): `add: <id>`, `update: <id> <old
        version> -> <new version>` or `remove: <id>`, the versions their plugin.toml's, so the title says what
        changed. PREVIEW is
        the address OUT/index.json will be served at. An update from a repository whose host
        forges.toml does not know gets OUT/<id>.diff, what changed, for the comment to link. Fails when a plugin does not pass. With PR_AUTHOR set,
        the comment tags the maintainer of each plugin it changes that is someone else's: whoever
        listed it from its current repository, the author of the commit that added its entry or
        last changed its repository.

An entry is plugins/<id>.toml:

    repository = "https://codeberg.org/someone/rufin-plugin-example"
    commit = "<the full commit id>"

Any git repository at an https address can be listed. forges.toml says where the forges it
knows show a commit's files and what changed between two, which the pull request's comment
links; the free licenses a plugin may have are in licenses.txt. rufin-plugin-check, from Rufin's own repository, reads each plugin as
Rufin does.
"""
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import tomllib
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLAIN_ID = re.compile(r"[A-Za-z0-9-]+")
COMMIT = re.compile(r"[0-9a-f]{40}")
MARKER = "<!-- plugin-check -->"


class Failed(Exception):
    pass


def git(*args, cwd=None):
    """Runs git on data only: no protocol but https and http, no hooks, no prompts."""
    command = [
        "git",
        "-c", "protocol.allow=never",
        "-c", "protocol.https.allow=always",
        "-c", "protocol.http.allow=always",
        "-c", "core.hooksPath=/dev/null",
        *args,
    ]
    done = subprocess.run(command, cwd=cwd, capture_output=True, text=True,
                          env={**os.environ, "GIT_TERMINAL_PROMPT": "0"})
    if done.returncode:
        raise Failed(done.stderr.strip().splitlines()[-1] if done.stderr.strip() else "git failed")
    return done.stdout


def forges():
    return tomllib.loads((ROOT / "forges.toml").read_text(encoding="utf-8"))


def repository_parts(repository):
    """The host and the path of a repository's address, as it is written or with .git."""
    address = urllib.parse.urlsplit(repository)
    path = address.path.strip("/").removesuffix(".git")
    if address.scheme not in ("https", "http") or not address.netloc or not path:
        raise Failed(f"{repository} is not the web address of a repository")
    if address.query or address.fragment or address.username:
        raise Failed(f"{repository} carries more than the repository's address")
    return address.netloc.lower(), path


def free_licenses():
    lines = (ROOT / "licenses.txt").read_text(encoding="utf-8").splitlines()
    return {line.strip() for line in lines if line.strip() and not line.startswith("#")}


LICENSE_FILE = re.compile(r"(?i)(licen[cs]e|copying)([.-].*)?")


def check_license(entry, folder, license):
    """A plugin has a free license, which its plugin.toml names (rufin-plugin-check sees that it
    names one) and a file of its states."""
    named = [part for part in re.split(r"[\s()]+", license) if part and part not in ("OR", "AND", "WITH")]
    unfree = [part for part in named if part not in free_licenses()]
    if not named or unfree:
        raise Failed(f"{entry['id']}: {', '.join(unfree) or license} is not a free license this "
                     "repository lists (licenses.txt)")
    held = any(LICENSE_FILE.fullmatch(path.name) for path in folder.iterdir() if path.is_file())
    if not held and not (folder / "LICENSES").is_dir():
        raise Failed(f"{entry['id']}: its repository holds no license file at this commit")


def read_entry(name, text):
    if not name.endswith(".toml") or not PLAIN_ID.fullmatch(name.removesuffix(".toml")):
        raise Failed(f"plugins/{name}: an entry is plugins/<id>.toml, the id of letters, digits and dashes")
    try:
        entry = tomllib.loads(text)
    except tomllib.TOMLDecodeError as error:
        raise Failed(f"plugins/{name}: {error}")
    unknown = set(entry) - {"repository", "commit"}
    if unknown:
        raise Failed(f"plugins/{name}: unknown keys {', '.join(sorted(unknown))}")
    if not isinstance(entry.get("repository"), str):
        raise Failed(f"plugins/{name}: repository is missing")
    if not isinstance(entry.get("commit"), str) or not COMMIT.fullmatch(entry["commit"]):
        raise Failed(f"plugins/{name}: commit is not a full commit id")
    entry["id"] = name.removesuffix(".toml")
    return entry


def entries_at(commit):
    """The entries of this repository at one of its commits, by id, as text."""
    names = [line.removeprefix("plugins/") for line in
             git("ls-tree", "--name-only", commit, "plugins/", cwd=ROOT).split()]
    return {name.removesuffix(".toml"): git("show", f"{commit}:plugins/{name}", cwd=ROOT)
            for name in names}


def fetch(entry, into):
    """The plugin's files at the listed commit, in the folder `into`."""
    git("clone", "--quiet", "--no-checkout", "--filter=blob:none", "--", entry["repository"], str(into))
    try:
        git("checkout", "--quiet", "--detach", entry["commit"], cwd=into)
    except Failed:
        raise Failed(f"{entry['id']}: {entry['repository']} has no commit {entry['commit']} on its branches")
    if (into / ".gitmodules").exists():
        raise Failed(f"{entry['id']}: a plugin has no submodules")
    return into


def files_of(folder):
    found = []
    for path in sorted(folder.rglob("*")):
        inside = path.relative_to(folder)
        if any(part.startswith(".") for part in inside.parts):
            continue
        if path.is_symlink():
            raise Failed(f"{inside.as_posix()} is a link: a plugin's files are plain files")
        if path.is_file():
            data = path.read_bytes()
            found.append({"name": inside.as_posix(), "sha256": hashlib.sha256(data).hexdigest(), "size": len(data)})
    return found


def check(entry, folder, before=None):
    """What rufin-plugin-check reads of the plugin in `folder`, which must be the plugin its
    entry lists."""
    command = ["rufin-plugin-check", str(folder)] + ([str(before)] if before else [])
    done = subprocess.run(command, capture_output=True, text=True)
    if done.returncode:
        raise Failed(f"{entry['id']}: {done.stderr.strip()}")
    report = json.loads(done.stdout)
    if report["id"] != entry["id"]:
        raise Failed(f"{entry['id']}: its plugin.toml says id {report['id']!r}")
    if repository_parts(report["repository"]) != repository_parts(entry["repository"]):
        raise Failed(f"{entry['id']}: its plugin.toml names the repository {report['repository']}")
    check_license(entry, folder, report["license"])
    return report


def listed(entry, folder, out):
    """The catalog's listing of a fetched plugin, its files copied to OUT/<id>/<commit>/."""
    base = f"{entry['id']}/{entry['commit']}/"
    files = files_of(folder)
    for file in files:
        copy = out / base / file["name"]
        copy.parent.mkdir(parents=True, exist_ok=True)
        copy.write_bytes((folder / file["name"]).read_bytes())
    return {
        "base": base,
        "manifest": (folder / "plugin.toml").read_text(encoding="utf-8"),
        "files": files,
    }


def write_catalog(out, plugins):
    out.mkdir(parents=True, exist_ok=True)
    (out / "index.json").write_text(json.dumps({"plugins": plugins}, ensure_ascii=False, indent=1) + "\n",
                                    encoding="utf-8")


def build(out):
    plugins, rows, failures = [], [], []
    for path in sorted((ROOT / "plugins").glob("*.toml")):
        try:
            entry = read_entry(path.name, path.read_text(encoding="utf-8"))
            with tempfile.TemporaryDirectory() as work:
                folder = fetch(entry, pathlib.Path(work) / "plugin")
                report = check(entry, folder)
                plugins.append(listed(entry, folder, pathlib.Path(out)))
                rows.append((report, entry["repository"].removesuffix(".git")))
        except Failed as failure:
            # One plugin that no longer reads is left out; the others are still listed.
            failures.append(str(failure))
    write_catalog(pathlib.Path(out), plugins)
    write_table(rows)
    print(f"{len(plugins)} plugins in {pathlib.Path(out) / 'index.json'}")
    for failure in failures:
        print(f"::warning::{failure}")


def write_table(rows):
    """Rewrites README.md's table of the listed plugins, by name: each linked to its repository,
    with its summary and its tags."""
    cell = lambda text: " ".join(str(text).split()).replace("|", "\\|")
    lines = ["| Plugin | Description | Tags |", "| --- | --- | --- |"]
    for report, repository in sorted(rows, key=lambda row: row[0]["name"].lower()):
        lines.append(f"| [{cell(report['name'])}]({repository}) | {cell(report['summary'])} "
                     f"| {cell(', '.join(report['tags']))} |")
    readme = ROOT / "README.md"
    text = readme.read_text(encoding="utf-8")
    before, rest = text.split("<!-- plugins -->\n", 1)
    _, after = rest.split("<!-- /plugins -->", 1)
    readme.write_text(f"{before}<!-- plugins -->\n" + "\n".join(lines) + f"\n<!-- /plugins -->{after}",
                      encoding="utf-8")


def listed_from(commit, plugin_id):
    """The repository the entry of `plugin_id` names at `commit`, without .git, or None."""
    try:
        text = git("show", f"{commit}:plugins/{plugin_id}.toml", cwd=ROOT)
        return str(tomllib.loads(text).get("repository", "")).removesuffix(".git") or None
    except (Failed, tomllib.TOMLDecodeError):
        return None


def maintainer(plugin_id, at="HEAD"):
    """The GitHub account that listed `plugin_id` from its current repository, as of commit
    `at`, or None: GitHub names the author of a commit by the account its email belongs to."""
    repository = os.environ.get("GITHUB_REPOSITORY")
    if not repository:
        return None
    for commit in git("log", "--format=%H", at, "--", f"plugins/{plugin_id}.toml", cwd=ROOT).split():
        now = listed_from(commit, plugin_id)
        if now is None:
            continue
        if now == listed_from(f"{commit}^", plugin_id):
            continue
        done = subprocess.run(["gh", "api", f"repos/{repository}/commits/{commit}", "--jq", ".author.login // empty"],
                              capture_output=True, text=True)
        return done.stdout.strip() or None
    return None


def lines(items):
    return "".join(f"- {item}\n" for item in items)


def check_pull_request(base, head, out, preview):
    # What the pull request changes is from where it left BASE.
    base = git("merge-base", base, head, cwd=ROOT).strip()
    before, after = entries_at(base), entries_at(head)
    outside = [name for name in git("diff", "--name-only", f"{base}...{head}", cwd=ROOT).split()
               if not name.startswith("plugins/")]
    plugins, parts, failures, titles = [], [], [], []
    author = os.environ.get("PR_AUTHOR", "").lower()
    for plugin_id in sorted(set(before) | set(after)):
        if before.get(plugin_id) == after.get(plugin_id):
            continue
        # A change to someone else's plugin is told to them.
        owner = maintainer(plugin_id, base) if author and plugin_id in before else None
        if owner and owner.lower() != author:
            parts.append(f"@{owner}, this changes `{plugin_id}`, which you maintain.\n")
        if plugin_id not in after:
            parts.append(f"**Removes {plugin_id}.**\n")
            titles.append(f"remove: {plugin_id}")
            continue
        try:
            entry = read_entry(f"{plugin_id}.toml", after[plugin_id])
            with tempfile.TemporaryDirectory() as work:
                folder = fetch(entry, pathlib.Path(work) / "plugin")
                old, unread, old_version = None, None, None
                if plugin_id in before:
                    old_entry = read_entry(f"{plugin_id}.toml", before[plugin_id])
                    # An id is taken by the repository it is listed from. One that moved, or a
                    # fork that keeps an unmaintained plugin going, is merged by hand past this.
                    if repository_parts(old_entry["repository"]) != repository_parts(entry["repository"]):
                        raise Failed(f"{plugin_id}: the id is taken, listed from {old_entry['repository']}; "
                                     "a maintainer merges a move to another repository by hand")
                    try:
                        old = fetch(old_entry, pathlib.Path(work) / "before")
                        old_version = check(old_entry, old)["version"]
                    except Failed as failure:
                        # What it may reach is then all shown, as a new plugin's is.
                        old, unread = None, str(failure)
                report = check(entry, folder, old)
                plugins.append(listed(entry, folder, pathlib.Path(out)))
                diff = None
                if old is not None:
                    diff = forge_address(entry, "compare", old=old_entry["commit"], new=entry["commit"])
                    if diff is None:
                        # A host forges.toml does not know: the changes are served beside the preview.
                        write_diff(old, folder, pathlib.Path(out) / f"{plugin_id}.diff")
                        diff = preview.rsplit("/", 1)[0] + f"/{plugin_id}.diff"
            if plugin_id not in before:
                titles.append(f"add: {plugin_id}")
            else:
                titles.append(f"update: {plugin_id} {old_version or '?'} -> {report['version']}")
            title = f"{report['name']} {report['version']} (`{plugin_id}`) by {report['author']}"
            source = f"{entry['repository']} at `{entry['commit'][:12]}`"
            tree = forge_address(entry, "tree", commit=entry["commit"])
            code = f"[Its code at this commit]({tree})" if tree else f"Its code: {source}."
            if plugin_id not in before:
                asks = report["access"]
                parts.append(f"**New plugin:** {title}, from {source}.\n\n{code}\n")
            elif old is None:
                asks = report["access"]
                parts.append(f"**Update:** {title}, from {source}. The version listed before "
                             f"does not read ({unread}), so all it may reach is shown.\n\n{code}\n")
            else:
                asks = report["asks_more"]
                parts.append(f"**Update:** {title}, from {source}.\n\n"
                             f"[Changes since the listed version]({diff})\n")
            parts.append(f"New access:\n{lines(asks)}" if asks else "No new access.\n")
        except Failed as failure:
            failures.append(str(failure))
    text = [MARKER + "\n"]
    if failures:
        text.append(f"Lint failed:\n{lines(failures)}\n")
    else:
        text.append("Lint passed.\n\n")
    text.extend(part + "\n" for part in parts)
    if outside:
        text.append(f"This pull request also changes files outside plugins/:\n{lines(f'`{name}`' for name in outside)}\n")
    if plugins and not failures:
        text.append(f"To try it, add `{preview}` as a source in Rufin.\n")
    out = pathlib.Path(out)
    write_catalog(out, plugins)
    out.with_name("comment.md").write_text("".join(text), encoding="utf-8")
    out.with_name("title.txt").write_text("; ".join(titles) or "Change the repository", encoding="utf-8")
    print("".join(text))
    if failures:
        sys.exit(1)


def forge_address(entry, page, **values):
    """Where the forge shows a page of the entry's repository, from forges.toml: `tree`, its
    files at a commit, or `compare`, what changed between two. None for a host it does not know."""
    host, _ = repository_parts(entry["repository"])
    forge = forges().get(host)
    if forge is None:
        return None
    return forge[page].format(repository=entry["repository"].removesuffix(".git"), **values)


def write_diff(old, new, path):
    """What changed in a plugin's files between two fetched versions of it, as a unified diff."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as pair:
        # Links named before and after, so the diff names the two versions so.
        (pathlib.Path(pair) / "before").symlink_to(old.resolve())
        (pathlib.Path(pair) / "after").symlink_to(new.resolve())
        done = subprocess.run(["diff", "--recursive", "--unified", "--new-file", "--exclude=.git",
                               "before", "after"], capture_output=True, text=True, cwd=pair)
    path.write_text(done.stdout, encoding="utf-8")


def main():
    commands = {"build": (build, 1), "check": (check_pull_request, 4)}
    if len(sys.argv) < 2 or sys.argv[1] not in commands or len(sys.argv) - 2 != commands[sys.argv[1]][1]:
        sys.exit(__doc__)
    function, _ = commands[sys.argv[1]]
    try:
        function(*sys.argv[2:])
    except Failed as failure:
        sys.exit(str(failure))


if __name__ == "__main__":
    main()
