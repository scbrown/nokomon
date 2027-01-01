#!/usr/bin/env bash
# Build the game with a pinned Godot and its export templates.
#
# Usage: scripts/build_game.sh web|linux|windows [...]
#   NOKOMON_SOUND_PACK=/path/to/folder scripts/build_game.sh web
#
# With a sound pack (see src/audio/sound_pack.gd), its files go into the game file.
# Without one the game has its own sounds and no voice.
#
# The game file carries the commit it was made from as res://commit.txt, so that a bug
# report from a built game names it. The file lies in the project only while the game is
# exported, and is gone afterwards, also when the build fails.
#
# Each build replaces build/<target>/. The first run downloads Godot and the
# export templates (1.3 GB) and keeps the four files it needs (330 MB) in
# build/tools/; set NOKOMON_BUILD_TOOLS to share that folder between checkouts.
# Every file is checked against its checksum before each use. Nothing outside
# the project and that folder is read or written, and no window is opened.
#
# Runs on Linux, and on Windows in Git Bash with the Windows editor of the same
# release. There, check the project out with core.autocrlf=false. Needs Python 3.11.
# On a Mac it stops at once: tools/live/nokomon-live start builds the web game there.
set -euo pipefail

version=4.7.1
release="https://github.com/godotengine/godot/releases/download/$version-stable"
templates="Godot_v$version-stable_export_templates.tpz"

template_dir="xdg/godot/export_templates/$version.stable"

# The official archives; their sha512 match the release's SHA512-SUMS.txt.
case "$(uname -s)" in
	Darwin)
		# Its tools are those of Linux, which a Mac cannot run: say so before 1.3 GB are fetched for nothing.
		echo "On a Mac this script builds nothing. tools/live/nokomon-live start builds the web game there," >&2
		echo "with a Godot for the Mac; the Linux and Windows games are built on those systems." >&2
		exit 2
		;;
	MINGW* | MSYS*)
		# This one starts the other and passes on what it prints.
		editor="Godot_v$version-stable_win64_console.exe"
		editor_zip="Godot_v$version-stable_win64.exe.zip"
		editor_zip_sha256="c7a289051eaefb460b0106b60e9cd5bee0ef55fd102dcb2bed1eb356cf3d90a1"
		editor_sha256="35dab11e04ece16a2b93035e65204f4a944a3e00b020d43e54409193379d5eef"
		started_editor_sha256="323f9c4cc5db674e98815cdd8e69da007d5efc779abedc8c0e42883b7fdea12a"
		started_editor="Godot_v$version-stable_win64.exe"
		editor_files=("$editor" "$started_editor")
		editor_sums="$editor_sha256  $editor
$started_editor_sha256  $started_editor"
		;;
	*)
		editor="Godot_v$version-stable_linux.x86_64"
		editor_zip="$editor.zip"
		editor_zip_sha256="c7ff14fd28472c8d4f193043de30278dcf7e5241a1dcf7566b02e27addaa33ba"
		editor_sha256="32f8d7596c4b41185512b1c49d69f2da3be018fd784a53e349fa92a98a97bcde"
		editor_files=("$editor")
		editor_sums="$editor_sha256  $editor"
		;;
esac
templates_sha256="86409db6200b6f8fd3230989c2d2002851f3dd18acf11d7bdbafddf5a0dd0f72"
# The templates used from theirs.
web_template_sha256="b7b7d7da29fc6cc2f4934fdd26cc571a40e7af57f716ea3eb7e18da720dae28a"
linux_template_sha256="2cb27aee3f7fdf763d0ae16972f6975606959a071f4cd33f6ef1429eb8385049"
windows_template_sha256="76269a403bb832599edeee4432a5b7a7e88c018eb5c9c798dfd8289359b0ec07"

archive_sums="\
$editor_zip_sha256  $editor_zip
$templates_sha256  $templates"
tool_sums="\
$editor_sums
$web_template_sha256  $template_dir/web_nothreads_release.zip
$linux_template_sha256  $template_dir/linux_release.x86_64
$windows_template_sha256  $template_dir/windows_release_x86_64.exe"

usage() {
	echo "Usage: scripts/build_game.sh web|linux|windows [...]" >&2
	exit 2
}

[[ $# -gt 0 ]] || usage
for target in "$@"; do
	[[ $target =~ ^(web|linux|windows)$ ]] || usage
done

sound_pack="${NOKOMON_SOUND_PACK:-}"
if [[ -n $sound_pack ]]; then
	sound_pack="$(cd "$sound_pack" && pwd)" || {
		echo "NOKOMON_SOUND_PACK is not a folder" >&2
		exit 1
	}
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mkdir -p build
# Keeps Godot from importing the builds as part of the project.
touch build/.gdignore
tools="${NOKOMON_BUILD_TOOLS:-build/tools}"
mkdir -p "$tools"
tools="$(cd "$tools" && pwd)"
if [[ -e sound_pack ]]; then
	echo "sound_pack/ is in the project, perhaps from a build that was broken off. Remove it." >&2
	exit 1
fi
# What only lies in the project while it is built.
made_here=()
clean_up() {
	if [[ ${#made_here[@]} -gt 0 ]]; then
		rm -rf -- "${made_here[@]}"
	fi
}
trap clean_up EXIT

tools_are_good() {
	(cd "$tools" && sha256sum --check >/dev/null 2>&1 <<<"$tool_sums")
}

# On Windows it may only be called python.
python_here() {
	if python3 --version >/dev/null 2>&1; then echo python3; else echo python; fi
}

# unpack ARCHIVE FOLDER FILE... puts files of a zip archive into the folder, without the
# folders they have in the archive. Git Bash may have no unzip.
unpack() {
	"$(python_here)" -c '
import pathlib, shutil, sys, zipfile
archive, folder, *names = sys.argv[1:]
with zipfile.ZipFile(archive) as files:
    for name in names:
        with files.open(name) as source, open(pathlib.Path(folder, pathlib.PurePosixPath(name).name), "wb") as target:
            shutil.copyfileobj(source, target, 1 << 20)
' "$@"
}

fetch_tools() {
	local download
	download="$(mktemp -d "$tools/download.XXXXXX")"
	# shellcheck disable=SC2064
	trap "rm -rf '$download'; clean_up" EXIT
	echo "Downloading Godot $version and its export templates"
	curl --fail --silent --show-error --location --retry 3 --parallel \
		--output "$download/$editor_zip" "$release/$editor_zip" \
		--output "$download/$templates" "$release/$templates"
	(cd "$download" && sha256sum --check <<<"$archive_sums")
	mkdir -p "$tools/$template_dir"
	unpack "$download/$editor_zip" "$tools" "${editor_files[@]}"
	unpack "$download/$templates" "$tools/$template_dir" templates/web_nothreads_release.zip \
		templates/linux_release.x86_64 templates/windows_release_x86_64.exe
	chmod +x "$tools/$editor"
	rm -rf "$download"
	trap clean_up EXIT
}

tools_are_good || fetch_tools
tools_are_good || {
	echo "The build tools in $tools do not match their checksums" >&2
	exit 1
}

# Without a display, even an engine error cannot open a dialog. Godot finds the
# templates through XDG_DATA_HOME, so installed ones are neither used nor changed.
unset DISPLAY WAYLAND_DISPLAY
export XDG_DATA_HOME="$tools/xdg" XDG_CONFIG_HOME="$tools/xdg" XDG_CACHE_HOME="$tools/xdg"
if [[ $editor == *.exe ]]; then
	# What Windows has in place of them.
	APPDATA="$(cygpath -w "$tools/xdg")"
	export APPDATA LOCALAPPDATA="$APPDATA"
fi

# Godot can report an error and still exit with 0.
run_godot() {
	local log status=0
	log="$(mktemp -p "$tools")"
	timeout 600 "$tools/$editor" --headless --path . "$@" >"$log" 2>&1 || status=$?
	if [[ $status -ne 0 ]] || grep -q 'ERROR' "$log"; then
		cat "$log" >&2
		rm -f "$log"
		echo "Godot failed (exit $status): $*" >&2
		return 1
	fi
	grep '^pack: ' "$log" || true
	rm -f "$log"
}

# The errors of a first import are normal, so only its exit code tells whether it finished.
first_import() {
	local log status=0
	log="$(mktemp -p "$tools")"
	timeout 600 "$tools/$editor" --headless --path . --editor --import --quit >"$log" 2>&1 || status=$?
	if [[ $status -ne 0 ]]; then
		echo "The first import did not finish (exit $status). Its last lines:" >&2
		# Enough for the report of a crash, about 30 lines, and the steps before it.
		tail -n 60 "$log" >&2
	fi
	rm -f "$log"
	return "$status"
}

echo "Making the answers of the journal from the book"
"$(python_here)" tools/knowledge/nokomon-know answers

echo "Importing the project"
# In a fresh checkout Godot loads scripts and the theme before it has imported the
# pictures they use, and reports each as an error. Only the import after it counts:
# everything is there by then, so what it still reports is a real fault. A first import
# that ended early, as in a crash, left that work undone, so it is made once more.
if [[ ! -d .godot/imported ]]; then
	first_import || first_import || true
fi
run_godot --editor --import --quit
if [[ -n $sound_pack ]]; then
	echo "Adding the sound pack"
	made_here+=(sound_pack)
	run_godot --script res://scripts/sound_pack.gd -- copy "$sound_pack" "$PWD/sound_pack"
	run_godot --editor --import --quit
fi

# The commit of the checkout, for bug reports; none where git does not know it.
commit="$(git rev-parse HEAD 2>/dev/null || true)"
if [[ $commit =~ ^[0-9a-f]{40}$ ]]; then
	made_here+=(commit.txt)
	printf '%s\n' "$commit" >commit.txt
else
	echo "git names no commit here: a bug report from this game says no commit" >&2
	commit=""
fi

for target in "$@"; do
	case $target in
		web) preset=Web file=index.html pack=index.pck ;;
		linux) preset=Linux file=nokomon.x86_64 pack=nokomon.pck ;;
		windows) preset=Windows file=nokomon.exe pack=nokomon.pck ;;
	esac
	echo "Building $target"
	rm -rf "build/$target"
	mkdir -p "build/$target"
	run_godot --export-release "$preset" "build/$target/$file"
	[[ -s build/$target/$file && -s build/$target/$pack ]] || {
		echo "Godot wrote no $target build" >&2
		exit 1
	}
	if [[ -n $commit ]] && ! grep -aqF "$commit" "build/$target/$pack"; then
		echo "The $target game file does not carry commit.txt; is it in the include_filter of export_presets.cfg?" >&2
		exit 1
	fi
	(cd "build/$target" && sha256sum -- * && du -b --total -- * | tail -n 1)
done
