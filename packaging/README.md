# Packaging and releases

- `linux/` – desktop entry, AppStream metadata and icon, used by the Flatpak and the release tarballs
- `screenshots/` – screenshots referenced by the AppStream metadata
- `flatpak/flatpak-flutter.yml` – the Flatpak manifest before [flatpak-flutter](https://github.com/TheAppgineer/flatpak-flutter) turns it into the offline manifest for Flathub
- `fdroid/one.jiri.easydict.yml` – the build recipe for [fdroiddata](https://gitlab.com/fdroid/fdroiddata)

## Making a release

All paths are relative to the root of the repository.

1. Raise the version in `app/pubspec.yaml` (e.g. `1.1.0+2`), `app/lib/version.dart` and the Windows fallback in `app/windows/runner/Runner.rc`. The number after `+` must grow. Update the three builds and current version in `packaging/fdroid/one.jiri.easydict.yml`.
2. Add the release date and notes to `packaging/linux/one.jiri.easydict.metainfo.xml`. Put the Android notes (up to 500 characters) in `app/fastlane/metadata/android/{en-US,cs-CZ}/changelogs/<code>.txt`. Add the build number to 1000, 2000 and 4000 for the three ABI codes (`1002.txt`, `2002.txt`, `4002.txt`).
3. Commit, tag and push with `git tag v1.1.0 && git push origin main v1.1.0`. The `Release` workflow builds Linux, Windows, macOS and Android and publishes a GitHub release.
4. In `packaging/flatpak/flatpak-flutter.yml`, point the app source to the new tag (`tag: v1.1.0` instead of `branch`), then generate and check the offline manifest for Flathub.

       cd packaging/flatpak
       flatpak-flutter.py flatpak-flutter.yml
       flatpak run --command=flathub-build org.flatpak.Builder --install one.jiri.easydict.yml
       flatpak run --command=flatpak-builder-lint org.flatpak.Builder manifest one.jiri.easydict.yml
       flatpak run --command=flatpak-builder-lint org.flatpak.Builder repo repo

   Copy the generated `one.jiri.easydict.yml` and `generated/` to the Flathub repository of the app.
5. After the first submission is accepted, F-Droid tracks new tags automatically (`UpdateCheckMode: Tags`).

## What goes in the packages

The dictionary, speech data and translation engine are built into the app. Translation models are separate. The Flatpak network permission and Android’s internet permission let users download the models they choose from Mozilla. No build needs them.

Keep the Linux bundle together. CMake compiles `easydict-api` with Flutter’s Dart SDK and installs it beside `easydict`. Both use the bundle’s `data/` and `lib/` directories. In Flatpak, run the API with `flatpak run --command=easydict-api one.jiri.easydict`.

## First submission

**Flathub:** fork `flathub/flathub`, branch off `new-pr`, add `one.jiri.easydict.yml` and `generated/`, and open a pull request against `new-pr` titled `Add one.jiri.easydict`. After approval, accept the invitation to the new repository within a week (GitHub 2FA is required). The app ID is under the jiri.one domain; Flathub verifies it with a token served at `https://jiri.one/.well-known/org.flathub.VerifiedApps.txt`.

**F-Droid:** fork `fdroid/fdroiddata` on GitLab, add `packaging/fdroid/one.jiri.easydict.yml` as `metadata/one.jiri.easydict.yml` and open a merge request. The descriptions and screenshots come from `app/fastlane/`.
