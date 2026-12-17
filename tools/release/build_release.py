"""Builds a release in packs (see CLAUDE.md, Release builds):

    python tools/release/build_release.py [--version 0.28.0] [--publish] [--no-checks]

0. plays the game's checks (tools/tests/run_checks.py, about 8 minutes) and
   stops if any fails; --no-checks skips them (for trying the build itself);
1. exports the game as a zip of every file (--export-pack) and the engine exe
   (--export-release, of which only the exe is kept);
2. splits the zip into packs (tools/release/split_packs.gd, by packs.json);
3. compiles the launcher (launcher/Launcher.cs) with the C# compiler every
   Windows has (.NET Framework 4.8), the Cinzel font inside it and the game's
   icon (icon.ico, tools/icons/bake_app_icon.gd) as its own;
4. writes manifest.json: the version, the engine, the launcher's sha256, the
   newest patch notes and each pack's file, size, sha256, kind and continent;
5. lays out build/release/AI RPG/ as it's installed: the launcher
   (AI RPG.exe), engine/ (the engine with this version's boot pack, and
   engine.txt naming it), versions/<v>/ with every pack and the manifest, and
   mods/ (with the example content mod, mods_examples/ember_knights, and
   docs/MODDING.md);
6. zips AI-RPG-v<v>-windows.zip (the launcher and the engine: the launcher
   unpacks its engine from it, and it's what the old in-game
   updater installs, its pack landing beside the launcher, which deletes it;
   the launcher then fetches the packs);
7. puts every release asset in build/release/assets/, the launcher as
   AI-RPG-Launcher.exe (for launchers updating themselves), and mod-kit.zip
   (mods/'s README, docs/MODDING.md and the example content mod, which the
   launcher unpacks into mods/; in the manifest as mod_kit).

--publish uploads them as GitHub release v<v> (marked Latest, its notes how
to install with the launcher and the patch notes), only when a release is
wanted. New players download only AI-RPG-Launcher.exe, which installs the game.
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPO = "BountieHuntre/ai-rpg"
MOD_KIT = "mod-kit.zip"
MODS_README = ("Put mods here: content mods (a folder or .zip holding a mod.json) and .pck/.zip packs.\n"
               "Turn them on for a profile in the launcher's Mods. How to make one: MODDING.md\n"
               "(the Mods page's Modding Guide opens it).\n"
               "ember_knights is an example content mod (off until you turn it on).\n")
GODOT = r"D:\Godot_v4.6\Godot_v4.6-stable_win64_console.exe"
CSC = r"C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
LAUNCHER_REFS = ["System.Windows.Forms.dll", "System.Drawing.dll", "System.Net.Http.dll", "System.Web.Extensions.dll",
                 "System.IO.Compression.dll", "System.IO.Compression.FileSystem.dll", "Microsoft.VisualBasic.dll"]
PRESET = "Windows Desktop"
EXE = "AI RPG.exe"
PACK = "AI RPG.pck"
NOTES_KEPT = 6


def run(args):
    print("  >", " ".join(args))
    result = subprocess.run(args, cwd=ROOT)
    if result.returncode != 0:
        sys.exit("failed: " + " ".join(args))


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def project_version():
    text = open(os.path.join(ROOT, "project.godot"), encoding="utf-8").read()
    match = re.search(r'config/version="([^"]+)"', text)
    return match.group(1) if match else "0.0.0"


def engine_version():
    out = subprocess.run([GODOT, "--version"], capture_output=True, text=True).stdout.strip()
    return ".".join(out.split(".")[:3])


def zip_folder(folder, zip_path, top, only=None):
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as out:
        for here, _dirs, files in os.walk(folder):
            for name in files:
                full = os.path.join(here, name)
                rel = os.path.relpath(full, folder).replace("\\", "/")
                if only is None or rel in only:
                    out.write(full, top + "/" + rel if top else rel)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", default=project_version())
    parser.add_argument("--out", default=os.path.join(ROOT, "build", "release"))
    parser.add_argument("--publish", action="store_true")
    parser.add_argument("--no-checks", action="store_true")
    args = parser.parse_args()
    version = args.version
    out = args.out
    work = os.path.join(out, "work")
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(os.path.join(work, "exe"))
    print("Release %s" % version)

    # 0. The checks: a release never goes out with one failing.
    if not args.no_checks:
        checks = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "tests", "run_checks.py")])
        if checks.returncode != 0:
            sys.exit("A check failed (above); fix it, or pass --no-checks to build anyway.")

    # 1. The export.
    all_zip = os.path.join(work, "all.zip")
    run([GODOT, "--headless", "--path", ROOT, "--export-pack", PRESET, all_zip])
    run([GODOT, "--headless", "--path", ROOT, "--export-release", PRESET, os.path.join(work, "exe", EXE)])

    # 2. The packs.
    packs_dir = os.path.join(work, "packs")
    run([GODOT, "--headless", "--path", ROOT, "-s", "res://tools/release/split_packs.gd", "--",
         "--zip=" + all_zip, "--out=" + packs_dir])
    summary = json.load(open(os.path.join(packs_dir, "packs.json"), encoding="utf-8"))

    # 3. The launcher.
    launcher = os.path.join(work, "launcher", EXE)
    os.makedirs(os.path.dirname(launcher))
    source = os.path.join(ROOT, "launcher", "Launcher.cs")
    font = os.path.join(ROOT, "assets", "fonts", "cinzel", "Cinzel-VariableFont_wght.ttf")
    # The compiler doesn't make the same bytes twice: launchers are told apart
    # by this fingerprint of their source and font, built into each.
    icon = os.path.join(ROOT, "icon.ico")
    launcher_id = hashlib.sha256(open(source, "rb").read() + open(font, "rb").read() + open(icon, "rb").read()).hexdigest()
    id_file = os.path.join(work, "launcher", "LauncherId.txt")
    with open(id_file, "w", encoding="utf-8") as handle:
        handle.write(launcher_id)
    run([CSC, "-nologo", "-target:winexe", "-optimize+", "-codepage:65001", "-out:" + launcher,
         "-win32icon:" + icon,
         "-resource:" + font + ",Cinzel.ttf", "-resource:" + id_file + ",LauncherId.txt"]
        + ["-r:" + ref for ref in LAUNCHER_REFS] + [source])

    # The mod kit: the mods folder's README, the guide and the example content
    # mod, which the launcher unpacks into mods/ (EnsureModKit).
    kit = os.path.join(work, "kit")
    shutil.copytree(os.path.join(ROOT, "mods_examples", "ember_knights"), os.path.join(kit, "ember_knights"))
    shutil.copy(os.path.join(ROOT, "docs", "MODDING.md"), os.path.join(kit, "MODDING.md"))
    with open(os.path.join(kit, "README.txt"), "w", encoding="utf-8", newline="\r\n") as handle:
        handle.write(MODS_README)
    kit_zip = os.path.join(work, MOD_KIT)
    zip_folder(kit, kit_zip, "")

    # 4. The manifest.
    notes = json.load(open(os.path.join(ROOT, "data", "patch_notes.json"), encoding="utf-8"))[:NOTES_KEPT]
    engine = engine_version()
    manifest = {"version": version, "engine": engine, "launcher_id": launcher_id, "launcher_sha256": sha256(launcher),
                "notes": notes, "packs": [],
                "mod_kit": {"file": MOD_KIT, "size": os.path.getsize(kit_zip), "sha256": sha256(kit_zip)}}
    for name, info in summary.items():
        path = os.path.join(packs_dir, name + ".pck")
        manifest["packs"].append({
            "name": name, "file": name + ".pck", "size": os.path.getsize(path), "sha256": sha256(path),
            "kind": info["kind"], "continent": info["continent"]})

    # 5. The folder as installed.
    game = os.path.join(out, "AI RPG")
    version_dir = os.path.join(game, "versions", version)
    engine_dir = os.path.join(game, "engine")
    os.makedirs(version_dir)
    os.makedirs(engine_dir)
    os.makedirs(os.path.join(game, "mods"))
    shutil.copy(launcher, os.path.join(game, EXE))
    shutil.copy(os.path.join(work, "exe", EXE), os.path.join(engine_dir, EXE))
    shutil.copy(os.path.join(packs_dir, "boot.pck"), os.path.join(engine_dir, PACK))
    with open(os.path.join(engine_dir, "engine.txt"), "w", encoding="utf-8") as handle:
        handle.write(engine)
    for pack in manifest["packs"]:
        shutil.copy(os.path.join(packs_dir, pack["file"]), os.path.join(version_dir, pack["file"]))
    with open(os.path.join(version_dir, "manifest.json"), "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent="\t")
    # The example content mod, the guide and the README.
    shutil.rmtree(os.path.join(game, "mods"))
    shutil.copytree(kit, os.path.join(game, "mods"))

    # 6. The zips, and 7. the assets.
    assets = os.path.join(out, "assets")
    os.makedirs(assets)
    zip_folder(game, os.path.join(assets, "AI-RPG-v%s-windows.zip" % version), "AI RPG",
               only={EXE, "engine/" + EXE, "engine/" + PACK, "engine/engine.txt"})
    shutil.copy(os.path.join(version_dir, "manifest.json"), os.path.join(assets, "manifest.json"))
    shutil.copy(launcher, os.path.join(assets, "AI-RPG-Launcher.exe"))
    shutil.copy(kit_zip, os.path.join(assets, MOD_KIT))
    for pack in manifest["packs"]:
        shutil.copy(os.path.join(packs_dir, pack["file"]), os.path.join(assets, pack["file"]))
    shutil.rmtree(work, ignore_errors=True)
    for name in sorted(os.listdir(assets)):
        print("  %-36s %8.1f MB" % (name, os.path.getsize(os.path.join(assets, name)) / 1e6))

    if args.publish:
        text = "\n".join([
            "**New to the game?** Download **AI-RPG-Launcher.exe** below and run it. It asks where to install "
            "the game, downloads it and keeps it up to date. Always the newest: "
            "https://github.com/%s/releases/latest/download/AI-RPG-Launcher.exe" % REPO,
            "",
            "**Already playing?** The launcher updates the game by itself.",
            "",
            "### What's new",
        ] + ["- " + line for line in (notes[0]["notes"] if notes else [])])
        files = [os.path.join(assets, name) for name in sorted(os.listdir(assets))]
        # A full release, so it's marked Latest and the link above always
        # gives the newest launcher.
        run(["gh", "release", "create", "v" + version, "--latest", "--title", "v" + version, "--notes", text] + files)


if __name__ == "__main__":
    main()
