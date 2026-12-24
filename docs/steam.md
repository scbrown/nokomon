# Steam upload

The Windows and Linux builds are ready for Steam before the Steamworks app
exists. Everything here checks them. Nothing here uploads them: a person does
that by hand once the account exists.

## What is in the repository

- `steam/app_build.vdf`: the SteamPipe build. It has one Windows depot and one
  Linux depot, takes its content from `build/` and describes the build as
  `Nokomon <version>`, where the version is `config/version` in `project.godot`.
  `Preview` is `1`, so steamcmd only lists what it would upload. `SetLive` is
  empty, so no branch goes live.
- `steam/depot_windows.vdf` and `steam/depot_linux.vdf`: each maps its build
  folder, `build/windows/` or `build/linux/`, to the top of its depot.
- `scripts/steam_depots.py`: the dry run.

The app number `1000000` and the depot numbers `1000001` (Windows) and
`1000002` (Linux) are placeholders. The dry run marks them as placeholders.

## Dry run

```sh
scripts/build_game.sh windows linux
scripts/steam_depots.py
```

It lists the files of each depot with their size and sha256. It fails when:

- a depot holds anything but its start file and `nokomon.pck`;
- one of those two files is missing, empty, smaller or larger than expected;
- a file is named like a key, a password, a Steam login file (`config.vdf`,
  `ssfn*`), source (`*.gd`, `*.tscn`, `project.godot`, scripts) or a test;
- the game pack contains a private key;
- the start file is not an x86-64 program for its system, or the Linux one
  cannot be started;
- the game pack was not made by the Godot version that `scripts/build_game.sh`
  pins;
- the build description does not give the game's version, does not map both
  folders, gives two depots the same number, or sets the public branch live.

CI builds both games on every pull request and runs the dry run. It also checks
that the dry run fails when a key file is planted in a depot and when a depot
file is missing. `tests/test_steam_depots.py` checks the same cases, and more,
on small stand-in builds.

## Uploading by hand

Only after the Steamworks app exists, and only by the account owner:

1. In Steamworks, create the app's depots for Windows and Linux. Set the launch
   options: `nokomon.exe` on Windows, `nokomon.x86_64` on Linux.
2. Create a private branch with a password, for example `internal`. Never upload
   to the default branch, which players get.
3. In a local copy only, replace the placeholder numbers in the three `.vdf`
   files with the real ones. Commit the numbers later if you like: they are not
   secret.
4. Build and run the dry run, as above. Upload nothing if it fails.
5. Run steamcmd with `Preview` still `1` and read what it would upload:

   ```sh
   steamcmd +login <account> +run_app_build "$PWD/steam/app_build.vdf" +quit
   ```

   steamcmd asks for the password and the Steam Guard code. Do not put them on
   the command line.
6. Set `Preview` to `0` and run it again. Then, in Steamworks, set the new build
   live on the private branch only.

## Credentials

The Steam account, its password, Steam Guard and any build account stay out of
the repository, CI and CI logs. When they exist they live in Infisical. steamcmd
keeps a login in `config/config.vdf` and `ssfn*` files in its own folder.
Never copy those into this repository or `build/`; the dry run refuses them.
CI never logs in to Steam and never uploads.
