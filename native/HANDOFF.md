# Apple Silicon handoff

Start a session in the Project E-Ink workspace on an Apple Silicon Mac with this goal.

```text
/goal Validate Kobuild develop on Apple Silicon using the latest tested Darwin-arm64 archive. Read the workspace and repository instructions, native/HANDOFF.md, native/PLAN.md and native/PROGRESS.md. Compare Kobalt OSS develop packages from the native tools and pinned Docker SDKs. Keep application sources unchanged. Record the evidence and remaining differences in native/PROGRESS.md. Do not publish, install on devices, change Git history or integrate into main.
```

## Start with the archive

Confirm `uname -sm` reports `Darwin arm64`. Follow the workspace build limits. Read the [hosted results](PROGRESS.md#hosted-ci-and-release-checks) first. The earlier Mac prototype used different tools and a different Kobalt revision.

1. Find the [native workflow](https://github.com/nicoverbruggen/kobuild/actions/workflows/native.yml) on `develop`. Use a successful run that includes the header fix (`48f308d`) and release automation (`fc21f3e`). Its `macos-archives` job must pass the link probe for all six targets. The old `ec0a1b3` archive lost eight headers per target. If the Mac job never gets a runner, retry that job while its inputs are available. The first retry worked on `macos-26`.
2. Download `kobuild-Darwin-arm64.tar`. Record the run, commit and SHA-256. Follow [Install from a host tar](../README.md#install-from-a-host-tar). If the artifact has expired, use a newer matching run or [prepare a local release](../README.md#prepare-a-local-release) with a fresh Qt 5 input directory. Avoid rebuilding LLVM when a tested archive is available.
3. On the Mac's normal filesystem, install one family, add the others and run `kobuild update`. Expect zero component bytes on repeat. Move the installation, update `KOBUILD_HOME` and use fresh output directories. Repeat the [archive probes](../.github/scripts/native-archives.sh) against the moved SDK. Check that both `xt_DSCP.h` and `xt_dscp.h` resolve correctly with the installed compiler drivers.

## Compare Kobalt packages

Use the same Kobalt OSS `develop` revision, build number, font table, dependency inputs and flags on both sides. The [Linux baseline](PROGRESS.md#linux-amd64-validation) used `76f63e8b`, build 2217. If the checkout has advanced, rebuild both sides at the same current revision. Record the image digests.

From Kobalt OSS, [prepare the dependencies](../README.md#update-and-build) and build offline with `kobuild build` for `qt5`, `qt6`, `kindle`, `kindle-softfp`, `pocketbook` and `pocketbook-armhf`. Run `kobuild archive kindle` and `kobuild archive pocketbook`. Compare all four ZIPs with Kobalt's pinned Docker builds. Label any AMD64 emulation. Check the [Android debug APK](../README.md#native-android-debug-apk) separately if the prerequisites are available.

For the third set, load `kobuild-readers.tar.gz` from the same run and follow the [reader image example](../README.md#build-the-reader-image) with the same application inputs. Use Docker on Linux AMD64 or enable AMD64 support for that container on the Mac. Compare the native ZIPs directly with these ZIPs as well. Check the executed code, embedded resources and file modes when hashes differ.

Use [compare-packages.py](../tools/compare-packages.py) with the reference first, `--readelf "$KOBUILD_HOME/current/host/bin/llvm-readelf"` and `--report` under the build directory. A nonzero exit can mean differences to review. Apply the [acceptance criteria](PLAN.md#acceptance-criteria). Check actual application builds, package contents, ABI and runtime behavior. Record timings and explain every material difference. Keep unresolved issues open.

## Validate the packaged builds

Run the finished packages in the appropriate emulated systems available in the workspace. Check Kobo firmware 4.x and 6.x and both runtime variants for Kindle and PocketBook where supported. Compare the pinned, native and consolidated builds on the same profile with the Type Tester EPUB. Start each from a clean installation. Check startup, opening the book, turning pages, closing the reader and reopening at the saved position after a system restart. Confirm which reader actually opened the book. Record package hashes, firmware, selected runtime, failures and missing coverage.

## Keep development history off main

Wait until the native and Docker builds produce usable, equivalent packages. Obtain explicit approval before any Git integration or history rewrite. Start from current `main` and selectively cherry-pick the production changes. Keep the tests, build and release workflows, user instructions and required notices. Leave this handoff, `native/PROGRESS.md`, `native/PLAN.md` and investigation history on `develop`.

Review mixed commits such as `2250a07`, `816695c` and `96eb14b` by path. Omit development notes when assembling each production commit. Deleting the files in a later commit would leave them in history. Inspect the proposed commit list, file history, diff and documentation links, then run the checks on the clean result. Use the `integrate` skill only after approval. Release and package publication require separate approval.
