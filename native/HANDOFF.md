# Apple Silicon handoff

Start a session in the Project E-Ink workspace on an Apple Silicon Mac with this goal.

```text
/goal Validate Kobuild develop on Apple Silicon. Reuse a tested Darwin-arm64 archive or build one locally. Read the workspace and repository instructions, native/HANDOFF.md, native/PLAN.md and native/PROGRESS.md. Compare Kobalt OSS develop packages from the native tools, pinned Docker SDKs and consolidated reader image. Keep application sources unchanged. Record the evidence and remaining differences in native/PROGRESS.md. Do not publish, install on devices, change Git history or integrate into main.
```

## Choose the Mac bundle

Build the Mac host tools once per SDK revision. Reuse the verified `kobuild-Darwin-arm64.tar` across Macs and Kobalt builds. Linux AMD64 already builds the six reader targets and the reader image. Linux ARM64 executables cannot replace macOS tools. The Mac recipe signs the Qt tools and runs the installed programs.

Confirm `uname -sm` reports `Darwin arm64`. Follow the workspace build limits. [Run 51316007697](https://github.com/nicoverbruggen/kobuild/actions/runs/51316007697) passed Linux and the reader image. GitHub cancelled multiple Mac attempts before assigning a runner. Use a matching [workflow](https://github.com/nicoverbruggen/kobuild/actions/workflows/native.yml) artifact if the Mac job passed all six link probes. Skip the [older archive](PROGRESS.md#hosted-ci-and-release-checks) from `ec0a1b3`. It lost eight headers per target.

## Build locally if no tested bundle is available

Use the [host prerequisites](../README.md#experimental-standalone-qt-5-sdk), Python 3.9 or later with lzma support and a fresh `build/` directory. From Kobuild, set `eink` to the absolute path of the workspace launcher. The commands below match the Linux run at `c093e3f`. If the diff reports other changes, select a matching revision and inputs before proceeding.

Extract the run’s `reader-inputs` artifact into `build/native-inputs/` with `SHA256SUMS` at its root. The artifact expires after one day. If the directory is absent, the first step recreates it from the pinned images. Only that step needs Docker or Podman with AMD64 support. A cold build also downloads LLVM, Qt 5 and GNU tar.

```sh
(
    set -eu
    revision=$(git rev-parse c093e3f)
    git diff --exit-code "$revision" -- . ':(exclude)native/*.md'
    if [ ! -e build/native-inputs ]; then
        "$eink" run --heavy -- bash -ec 'sha256sum() { shasum -a 256 "$@"; }; source .github/scripts/native-inputs.sh'
    fi
    "$eink" run --heavy -- bash .github/scripts/native-archives.sh Darwin-arm64 "2.0.0-ci.$revision"
)
```

The archive job installs `build/kobuild-Darwin-arm64.tar`, checks all six targets and prints its SHA-256. Keep the tar locally. The [release workflow](../README.md#version-2-releases) still requires its own Mac job. It cannot consume a local tar automatically. Plan a separate, approved upload of the validated bundle for download. Do not publish during validation.

## Verify the archive

Record the source revision, input source and SHA-256. Follow [Install from a host tar](../README.md#install-from-a-host-tar). Install one family on the Mac’s normal filesystem, add the others and run `kobuild update`. Expect zero component bytes on repeat. Move the installation, update `KOBUILD_HOME` and use fresh output directories. Repeat the [archive probes](../.github/scripts/native-archives.sh) against the moved SDK. Check that both `xt_DSCP.h` and `xt_dscp.h` resolve correctly.

## Compare Kobalt packages

Use the same Kobalt OSS `develop` revision, build number, font table, dependency inputs and flags on both sides. The [Linux baseline](PROGRESS.md#linux-amd64-validation) used `76f63e8b`, build 2217. If the checkout has advanced, rebuild both sides at the same current revision. Record the image digests.

From Kobalt OSS, [prepare the dependencies](../README.md#update-and-build) and build offline with `kobuild build` for `qt5`, `qt6`, `kindle`, `kindle-softfp`, `pocketbook` and `pocketbook-armhf`. Run `kobuild archive kindle` and `kobuild archive pocketbook`. Compare all four ZIPs with Kobalt's pinned Docker builds. Label any AMD64 emulation. Check the [Android debug APK](../README.md#native-android-debug-apk) separately if the prerequisites are available.

For the third set, load `kobuild-readers.tar.gz` from the matching Linux run and follow the [reader image example](../README.md#build-the-reader-image) with the same application inputs. Use Docker on Linux AMD64 or enable AMD64 support for that container on the Mac. Compare the native ZIPs directly with these ZIPs as well. Check the executed code, embedded resources and file modes when hashes differ.

Use [compare-packages.py](../tools/compare-packages.py) with the reference first, `--readelf "$KOBUILD_HOME/current/host/bin/llvm-readelf"` and `--report` under the build directory. A nonzero exit can mean differences to review. Apply the [acceptance criteria](PLAN.md#acceptance-criteria). Check actual application builds, package contents, ABI and runtime behavior. Record timings and explain every material difference. Keep unresolved issues open.

## Validate the packaged builds

Run the finished packages in the appropriate emulated systems available in the workspace. Check Kobo firmware 4.x and 6.x and both runtime variants for Kindle and PocketBook where supported. Compare the pinned, native and consolidated builds on the same profile with the Type Tester EPUB. Start each from a clean installation. Check startup, opening the book, turning pages, closing the reader and reopening at the saved position after a system restart. Confirm which reader actually opened the book. Wait for pagination before comparing percentages. Compare the saved text position and displayed pixels. Record package hashes, firmware, selected runtime, failures and missing coverage.

## Keep development history off main

Wait until the native and Docker builds produce usable, equivalent packages. Obtain explicit approval before any Git integration or history rewrite. Start from current `main` and selectively cherry-pick the production changes. Keep the tests, build and release workflows, user instructions and required notices. Leave this handoff, `native/PROGRESS.md`, `native/PLAN.md` and investigation history on `develop`.

Review mixed commits such as `2250a07`, `816695c` and `96eb14b` by path. Omit development notes when assembling each production commit. Deleting the files in a later commit would leave them in history. Inspect the proposed commit list, file history, diff and documentation links, then run the checks on the clean result. Use the `integrate` skill only after approval. Release and package publication require separate approval.
