#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile


entry = Path(os.path.abspath(__file__))
while entry.is_symlink():
    entry = entry.parent / entry.readlink()
SCRIPT = entry.resolve()
ROOT = (
    entry.parents[2] if entry.parent.parts[-2:] == (".ai", "desktop")
    else entry.parents[1]
).resolve()
APP_ID = "one.jiri.easydict"
INPUTS = (
    "app/.metadata", "app/pubspec.yaml", "app/pubspec.lock", "app/l10n.yaml",
    "app/bin", "app/lib", "app/linux", "app/native", "app/translator", "app/assets",
    "app/tool/build_dictionary.sh", "data/tools", "data/en-cs",
    "data/cs-forms", "data/en-forms", "data/frequency",
)
FLUTTER_FLAGS = ("--no-version-check", "--suppress-analytics")
BUILD_ERRORS = (OSError, RuntimeError, ValueError, subprocess.SubprocessError)


def git(*args):
    return subprocess.check_output(["git", "-C", ROOT, *args])


def notify(message, *, error=False):
    if command := shutil.which("notify-send"):
        try:
            subprocess.run(
                [command, f"--icon={APP_ID}", "--app-name=EasyDict",
                 f"--urgency={'critical' if error else 'normal'}", "EasyDict", message],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2,
            )
        except (OSError, subprocess.SubprocessError):
            pass


def report_error(message):
    print(f"EasyDict: {message}", file=sys.stderr)
    notify(message, error=True)


def latest_revision():
    try:
        subprocess.run(
            ["git", "-C", ROOT, "fetch", "--quiet", "--no-tags", "origin",
             "+refs/heads/main:refs/remotes/origin/main"],
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0", "SSH_ASKPASS_REQUIRE": "never"},
            stderr=subprocess.PIPE, check=True, timeout=8,
        )
    except subprocess.SubprocessError:
        print("EasyDict: could not check for updates. Using the last fetched main.",
              file=sys.stderr)
    return git("rev-parse", "--verify", "refs/remotes/origin/main").decode().strip()


def find_flutter(state):
    explicit = os.environ.get("EASYDICT_FLUTTER_BIN")
    saved = state / "flutter-bin"
    remembered = os.fsdecode(saved.read_bytes()) if saved.is_file() else None
    candidates = (explicit,) if explicit else (
        remembered, "flutter", Path.home() / ".local/bin/flutter",
    )
    for candidate in candidates:
        if candidate and (executable := shutil.which(candidate)):
            executable = Path(os.path.abspath(executable))
            output = subprocess.check_output(
                [executable, *FLUTTER_FLAGS, "--version", "--machine"],
            )
            sdk = json.loads(output)
            if not sdk.get("flutterRoot"):
                raise RuntimeError("Flutter did not report its SDK path.")
            return executable, output
    raise RuntimeError("Flutter SDK was not found. Set EASYDICT_FLUTTER_BIN.")


def release_ready(release):
    binaries = (release / "easydict", release / "easydict-api")
    return all(binary.is_file() and os.access(binary, os.X_OK) for binary in binaries) and all(
        (release / path).is_file()
        for path in ("lib/libapp.so", "lib/libeasydict_speech.so",
                     "lib/libeasydict_translate.so",
                     "data/flutter_assets/assets/dictionary/easydict.sqlite")
    )


def build(state, release, revision, flutter):
    log_path = state / "build.log"
    notify("Building the current version of EasyDict.")
    with tempfile.TemporaryDirectory(prefix="build-", dir=state) as directory:
        source = Path(directory)
        app = source / "app"
        with log_path.open("w", encoding="utf-8") as log:
            print(f"EasyDict build from {revision}", file=log, flush=True)
            try:
                archive = subprocess.check_output(
                    ["git", "-C", ROOT, "archive", revision, "--", *INPUTS], stderr=log,
                )
                subprocess.run(
                    ["tar", "-xf", "-"], cwd=source, input=archive, stderr=log, check=True,
                )
                for command in (
                    ["./tool/build_dictionary.sh"],
                    [flutter, *FLUTTER_FLAGS, "pub", "get", "--enforce-lockfile"],
                    [flutter, *FLUTTER_FLAGS, "build", "linux", "--release", "--no-pub"],
                ):
                    subprocess.run(
                        command, cwd=app, stdout=log, stderr=subprocess.STDOUT,
                        check=True,
                    )
                bundles = list((app / "build/linux").glob("*/release/bundle"))
                if len(bundles) != 1 or not release_ready(bundles[0]):
                    raise RuntimeError("Incomplete Linux release bundle.")
                release.parent.mkdir(exist_ok=True)
                bundles[0].rename(release)
            except BUILD_ERRORS as error:
                print(error, file=log)
                raise RuntimeError(f"Build failed. See {log_path}") from error


def prepare(state, *, status, remember_flutter=False):
    revision = latest_revision()
    flutter, sdk = find_flutter(state)
    inputs = git("ls-tree", "-r", "-z", revision, "--", *INPUTS)
    fingerprint = hashlib.sha256(
        inputs + sdk + platform.machine().encode() + SCRIPT.read_bytes(),
    ).hexdigest()
    release = state / "releases" / fingerprint
    if status:
        print(json.dumps({"revision": revision, "current": release_ready(release)}))
        return None
    if not release_ready(release):
        if release.exists():
            shutil.rmtree(release)
        build(state, release, revision, flutter)
    pending = state / "current.new"
    pending.unlink(missing_ok=True)
    pending.symlink_to(release.relative_to(state), target_is_directory=True)
    pending.replace(state / "current")
    prune(release)
    if remember_flutter:
        (state / "flutter-bin").write_bytes(os.fsencode(flutter))
    return release / "easydict"


def prune(current):
    # Releases before 1.1 lack the API and translation library.
    releases = sorted(
        (path for path in current.parent.iterdir() if (path / "easydict").is_file()),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    for release in releases[3:]:
        if release == current:
            continue
        with (release / "easydict").open("rb") as binary:
            try:
                fcntl.flock(binary, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                continue
            shutil.rmtree(release)


def desktop_quote(value):
    escaped = value.replace("\\", "\\\\")
    for char in ('"', "`", "$"):
        escaped = escaped.replace(char, "\\" + char)
    return '"' + escaped.replace("\\", "\\\\").replace("%", "%%") + '"'


def install(state, prefix, data_home=None):
    launcher = prefix / "bin/easydict"
    launcher.parent.mkdir(parents=True, exist_ok=True)
    programs = (
        (launcher, SCRIPT),
        (launcher.with_name("easydict-api"), SCRIPT.with_name("easydict-api")),
    )
    for link, source in programs:
        if link.is_symlink() and link.resolve() == (state / source.name).resolve():
            continue
        if link.exists() or link.is_symlink():
            raise RuntimeError(f"Another installation owns {link}.")
    for link, source in programs:
        installed = state / source.name
        if source != installed.resolve():
            pending = installed.with_suffix(".new")
            shutil.copy2(source, pending)
            pending.replace(installed)
        if not link.is_symlink():
            link.symlink_to(installed)
    data_home = data_home or prefix / "share"
    theme = data_home / "icons/hicolor"
    desktop = data_home / f"applications/{APP_ID}.desktop"
    icon = theme / f"scalable/apps/{APP_ID}.svg"
    packaging = "refs/remotes/origin/main:packaging/linux"
    icon.parent.mkdir(parents=True, exist_ok=True)
    icon.write_bytes(git("show", f"{packaging}/{icon.name}"))
    if (theme / "icon-theme.cache").is_file() and (
        tool := shutil.which("gtk-update-icon-cache")
    ):
        subprocess.run([tool, "-q", "-f", "-t", theme], check=True)
    desktop.parent.mkdir(parents=True, exist_ok=True)
    template = git("show", f"{packaging}/{desktop.name}").decode()
    # GIO checks the executable path before expanding percent escapes.
    command = f"/usr/bin/env python3 {desktop_quote(str(launcher))}"
    desktop.write_text(
        template.replace("Exec=easydict", f"Exec={command}")
        .replace("StartupNotify=true", "StartupNotify=false"),
        encoding="utf-8",
    )
    for tool, target in (
        ("desktop-file-validate", desktop),
        ("update-desktop-database", desktop.parent),
    ):
        if command := shutil.which(tool):
            subprocess.run([command, target], check=True)
    print(desktop)


def main(argv):
    parser = argparse.ArgumentParser(description="EasyDict Linux desktop launcher")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--install", action="store_true", help="Install for this user")
    mode.add_argument("--status", action="store_true", help="Check if the build is current")
    mode.add_argument("--build-only", action="store_true", help="Build without opening a window")
    command = bool(argv) and argv[0] in ("--install", "--status", "--build-only", "-h", "--help")
    args = parser.parse_args(argv if command else [])
    words = argv[1:] if argv[:1] == ["--"] else argv
    try:
        git_dir = Path(os.fsdecode(
            git("rev-parse", "--path-format=absolute", "--git-common-dir"),
        ).rstrip("\n"))
        state = (git_dir.parent if git_dir.name == ".git" else ROOT) / ".ai/desktop"
        state.mkdir(parents=True, exist_ok=True)
        with (state / "build.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            try:
                if not args.status:
                    for leftover in state.glob("build-*"):
                        if leftover.is_dir() and not leftover.is_symlink():
                            shutil.rmtree(leftover)
                binary = prepare(state, status=args.status, remember_flutter=args.install)
            except BUILD_ERRORS as error:
                current = state / "current"
                if command or not release_ready(current):
                    raise
                binary = current.resolve() / "easydict"
                report_error(f"{error}\nOpening the last good build.")
            if args.install:
                data_home = Path(os.environ.get("XDG_DATA_HOME", ""))
                install(state, Path.home() / ".local", data_home if data_home.is_absolute() else None)
            elif not command:
                # Keep the release's assets available until the window exits.
                lease = os.open(binary, os.O_RDONLY)
                fcntl.flock(lease, fcntl.LOCK_SH)
                os.set_inheritable(lease, True)
        if args.build_only:
            print(binary)
        elif not command:
            os.execv(binary, [str(binary), *words])
        return 0
    except BUILD_ERRORS as error:
        report_error(str(error))
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
