# Apple Silicon handoff

See [build 2258](PROGRESS.md#docker-free-local-builds-on-apple-silicon) for the local validation results and verified archive. The historical commands below reproduce the earlier baseline. For the current recipes, capture fresh inputs with `.github/scripts/native-inputs.sh` and use the same source tree for `.github/scripts/native-archives.sh`. The old eight-stream artifact lacks the two Kobo test runtimes. Keep existing verified archives outside the recipe output directory.

To repeat the validation, start a session in the Project E-Ink workspace on an Apple Silicon Mac with this goal.

```text
/goal Validate Kobuild develop on Apple Silicon. Reuse a tested Darwin-arm64 archive or build one locally. Read the workspace and repository instructions, native/HANDOFF.md, native/PLAN.md and native/PROGRESS.md. Compare Kobalt OSS develop packages from the native tools, pinned Docker SDKs and consolidated reader image. Keep application sources unchanged. Record the evidence and remaining differences in native/PROGRESS.md. Do not publish, install on devices, change Git history or integrate into main.
```

## Linux AMD64 results

The downloaded Linux SDK and the SDK in the reader image from [run 51316007697](https://github.com/nicoverbruggen/kobuild/actions/runs/51316007697) matched offline by file content, permissions and link targets. All six ARM link probes produced byte-identical executables. The [Kobalt application builds](PROGRESS.md#combined-linux-reader-image) produced different ZIPs. Use the results below as a baseline for the Mac comparison.

The tests used Kobalt OSS `76f63e8b`, build 2217, from the pinned SDK images, the native Linux tools and the consolidated reader image.

| Target | What passed on AMD64 | Coverage limit |
| --- | --- | --- |
| Kobo Qt 5 and Qt 6 | All six firmware runs passed on 4.x and 6.x. The displayed pages matched after pagination. | The separate [Qt 5 loader probe](PROGRESS.md#compatibility) also failed on a C control program. Keep that result inconclusive. |
| Kindle | All six ARM user-mode checks passed with the Paperwhite 5 and 3 runtime libraries. | Full firmware startup, page turns and saved positions remain unverified. |
| PocketBook soft-float | All three builds opened Type Tester on emulated InkPad Color 3 firmware `U743k3_6.10.2854`. After two turns, a clean exit and a cold start, each restored page 3 of 52. All 12 captures matched outside the clock digits. | The firmware stalled during an in-place reset. Restart the emulator with the same disk to check persistence. |
| PocketBook hard-float | The Rockchip loader resolved 35 dependencies per reader. Each build passed seven checks, one for the reader alone and one with each of six plugins. | The InkPad selected soft-float. Hard-float rendering and resume still need a compatible system. |

All three PocketBook ZIPs had the same paths. Only the two reader executables differed in content between the native and consolidated builds, including changes in `.text` and `.rodata`. Compared with the pinned build, both platform plugins also differed in content. The plugins had mode `0755` in the native ZIP and `0644` in both image ZIPs. Check permissions in the ZIP because the emulated FAT volume does not preserve them.

## Repeat the Apple Silicon checks

Start with the corrected Darwin archive. Verify installation and relocation, build all four Kobalt ZIPs and repeat the runtime checks with the Mac outputs. Record which tests ran under full firmware and which used only a loader. If a target is unavailable, record the gap and continue with the other targets.

### Choose the Mac bundle

Build the Mac host tools once per SDK revision. Reuse the verified `kobuild-Darwin-arm64.tar` across Macs and Kobalt builds. Linux AMD64 already builds the six reader targets and the reader image. Linux ARM64 executables cannot replace macOS tools. The Mac recipe signs the Qt tools and runs the installed programs.

Confirm `uname -sm` reports `Darwin arm64`. Follow the workspace build limits. GitHub cancelled all three Mac attempts for run `51316007697` before assigning a runner. Build locally unless a matching [workflow](https://github.com/nicoverbruggen/kobuild/actions/workflows/native.yml) artifact passed the checks for all 48 header pairs. Skip the [older archive](PROGRESS.md#hosted-ci-and-release-checks) from `ec0a1b3`. It lost eight headers per target.

### Build locally if no tested bundle is available

Use the [host prerequisites](../README.md#experimental-standalone-qt-5-sdk), Python 3.9 or later with lzma support and a fresh `build/` directory. From Kobuild, set `eink` to the absolute path of the workspace launcher. Select the Linux run for the current commit. If only Markdown has changed since that run, set `KOBUILD_REVISION` to the run’s commit SHA. If the diff reports other changes, select a matching revision and inputs before proceeding.

Extract the run’s `reader-inputs` artifact into `build/native-inputs/` with `SHA256SUMS` at its root. The artifact expires after one day. If the directory is absent, the first step recreates it from the pinned images. Only that step needs Docker or Podman with AMD64 support. A cold build also downloads LLVM, Qt 5 and GNU tar.

```sh
(
    set -eu
    revision=$(git rev-parse "${KOBUILD_REVISION:-HEAD}")
    git diff --exit-code "$revision" -- . ':(exclude)native/*.md'
    if [ ! -e build/native-inputs ]; then
        "$eink" run --heavy -- bash -ec 'sha256sum() { shasum -a 256 "$@"; }; source .github/scripts/native-inputs.sh'
    fi
    "$eink" run --heavy -- bash .github/scripts/native-archives.sh Darwin-arm64 "2.0.0-ci.$revision"
)
```

The archive job installs `build/kobuild-Darwin-arm64.tar`, checks all six targets and prints its SHA-256. Keep the tar locally. The [release workflow](../README.md#version-2-releases) still requires its own Mac job. It cannot consume a local tar automatically. Plan a separate, approved upload of the validated bundle for download. Do not publish during validation.

### Verify the archive

Record the source revision, input source and SHA-256. Follow [Install from a host tar](../README.md#install-from-a-host-tar). Install one family on the Mac’s normal filesystem, add the others and run `kobuild update`. Expect zero component bytes on repeat. Move the installation, update `KOBUILD_HOME` and use fresh output directories.

From Kobuild, run `"$eink" run --heavy -- bash .github/scripts/native-probes.sh` with the moved `KOBUILD_HOME` exported. The [archive checks](../.github/scripts/native-probes.sh) verify checksums, run all nine Qt generators and compile both spellings of all eight [Netfilter header pairs](unpack.sh) for each of the six targets. Linux passed all 48 pairs with the Mac layout. Repeat on a case-insensitive Mac volume with the Darwin tools.

### Compare Kobalt packages

Use the same Kobalt OSS `develop` revision, build number, font table, dependency inputs and flags for all three builds. If the checkout has advanced since the [Linux baseline](PROGRESS.md#linux-amd64-validation), rebuild all three at the same current revision. Record the image digests.

From Kobalt OSS, [prepare the dependencies](../README.md#update-and-build) and build offline with `kobuild build` for `qt5`, `qt6`, `kindle`, `kindle-softfp`, `pocketbook` and `pocketbook-armhf`. Run `kobuild archive kindle` and `kobuild archive pocketbook`. Compare all four ZIPs with Kobalt's pinned Docker builds. Label any AMD64 emulation. Check the [Android debug APK](../README.md#native-android-debug-apk) separately if the prerequisites are available.

For the third set, load `kobuild-readers.tar.gz` from the matching Linux run and follow the [reader image example](../README.md#build-the-reader-image) with the same application inputs. Use Docker on Linux AMD64 or enable AMD64 support for that container on the Mac. Compare the native ZIPs directly with these ZIPs as well. Check the executed code, embedded resources and file modes when hashes differ.

Use [compare-packages.py](../tools/compare-packages.py) with the reference first, `--readelf "$KOBUILD_HOME/current/host/bin/llvm-readelf"` and `--report` under the build directory. A nonzero exit can mean differences to review. Apply the [acceptance criteria](PLAN.md#acceptance-criteria). Check actual application builds, package contents, ABI and runtime behavior. Record timings and explain every material difference. Keep unresolved issues open.

### Validate the packaged builds

Run the finished packages in the appropriate emulated systems available in the workspace. Check Kobo firmware 4.x and 6.x and both runtime variants for Kindle and PocketBook where supported. Compare the pinned, native and consolidated builds on the same profile with the Type Tester EPUB. Start each from a clean installation. Check startup, opening the book, turning pages, closing the reader and reopening at the saved position after a system restart. Confirm which reader actually opened the book. Wait for pagination before comparing percentages. Compare the saved text position and displayed pixels. Record package hashes, firmware, selected runtime, failures and missing coverage.

## Keep development history off main

Wait until the native and Docker builds produce usable, equivalent packages. Obtain explicit approval before any Git integration or history rewrite. Start from current `main` and selectively cherry-pick the production changes. Keep the tests, build and release workflows, user instructions and required notices. Leave this handoff, `native/PROGRESS.md`, `native/PLAN.md` and investigation history on `develop`.

Review mixed commits such as `2250a07`, `816695c` and `96eb14b` by path. Omit development notes when assembling each production commit. Deleting the files in a later commit would leave them in history. Inspect the proposed commit list, file history, diff and documentation links, then run the checks on the clean result. Use the `integrate` skill only after approval. Release and package publication require separate approval.
