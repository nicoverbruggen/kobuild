# kobuild

Kobalt build tooling. This repository builds SDK images for Kobo, Kindle, PocketBook, Android and the Linux desktop. The Qt5 and Qt6 SDKs target Kobo firmware 4.x and 5.x/6.x, respectively. The Android SDK builds standalone ARM64 APKs. The Linux SDK builds and tests desktop clients. Application dependencies and patches stay in the application repository.

For production builds, keep using the pinned SDK images. Kobuild 2.0 is ready for local testing. There is no public 2.0 release yet.

| Goal | What to use |
| --- | --- |
| Build locally without Docker or compiling LLVM | [Install a native SDK](#install-and-build) from a host tar or a published release |
| Test a build from `develop` | [Download temporary Actions artifacts](#native-ci-artifacts) |
| Build all six reader targets in CI | [Use the AMD64 or ARM64 reader image](#build-the-reader-image) with Docker or Podman |
| Build the tools from source | [Prepare a local release](#prepare-a-local-release) |
| Maintain release downloads and container packages | [Version 2 releases](#version-2-releases) |

## Build locally

```sh
./build.sh nickel-qt5
./build.sh nickel-qt6
./build.sh android
./build.sh linux
./build.sh kindle
./build.sh kindle-softfp
./build.sh pocketbook
```

The Kindle soft-float and PocketBook builds need `curl` and `shasum` on the host. The Kindle soft-float build also needs `jq`.

Local builds use `localhost/kobuild:<target>` tags. The build script prefers Docker when installed. Set `CONTAINER_ENGINE=podman` to select Podman. Builds use two compiler jobs by default. Set `JOBS` to change it.

Use `nickel-qt5` and `nickel-qt6` for new builds and image references. The old names `qt5` and `qt6` are compatibility aliases planned for future deprecation. Local builds and published releases tag the same images under both names.

## Kobo

Linux AMD64 and ARM64 hosts both produce ARM32 Kobo binaries. The Qt5 SDK check verifies that the compiler uses the NickelTC sysroot's glibc 2.19 headers, which match Kobo firmware 4.x.

To configure and compile a CMake project:

```sh
docker run --rm -v "$PWD:/work" -w /work localhost/kobuild:nickel-qt6 \
    sh -c 'cmake -S . -B build/nickel-qt6 -G Ninja && cmake --build build/nickel-qt6 --parallel 2'
```

## Kobuild 2.0 native SDKs

Choose the archive for the machine that runs the build. Linux x86-64, Linux ARM64 and Apple Silicon archives target the same readers. Kobalt's existing build commands still use their pinned images. Use `kobuild` directly from Kobalt OSS for local builds without Docker. The build host does not need a Kobuild checkout. Creating a new SDK release still requires the pinned images on the input producer.

One host kit supplies Clang 20.1.8, LLD and the LLVM binary tools for all six ARM32 readers. Each target has its own system headers, runtime libraries, GCC support objects and float ABI. Kindle and PocketBook share the Qt 6.8.3 generators. Kobo uses Qt 5.2.1 or 6.5.2. Android uses its own NDK compiler.

### Install and build

The installer uses Bash and CMake 3.22 or later. Set `KOBUILD_HOME` to an absolute, dedicated directory without spaces on a filesystem that supports hard links. Keep it separate from the download directory.

#### Install from a host tar

Use this method for a [CI artifact](#native-ci-artifacts) or a complete release download. Verify the tar's SHA-256 against the job log or the release's `SHA256SUMS` before extracting it. Start in the directory that contains the tar. The example uses `shasum`, creates a new directory and installs only Kindle. You can disconnect from the network after downloading the tar.

```sh
export KOBUILD_RELEASE="$PWD/build/reader-release"
export KOBUILD_HOME="$PWD/build/reader-sdk"
mkdir -p build
mkdir "$KOBUILD_RELEASE" &&
    tar -xf "kobuild-$(uname -s)-$(uname -m).tar" -C "$KOBUILD_RELEASE" &&
    (cd "$KOBUILD_RELEASE" && shasum -a 256 -c SHA256SUMS) &&
    export PATH="$KOBUILD_RELEASE:$PATH" &&
    kobuild install kindle
```

#### Download only selected families

Once a [GitHub Release](https://github.com/nicoverbruggen/kobuild/releases) is available, download `kobuild` and `install.cmake` from the same tag. Verify both files against that release's `SHA256SUMS`. Put them together in a directory on your PATH and make `kobuild` executable. Copy the download URL and the SHA-256 for your host from the release notes. Replace both placeholders below.

```sh
export KOBUILD_HOME="$PWD/build/reader-sdk"
export KOBUILD_RELEASE="https://github.com/nicoverbruggen/kobuild/releases/download/<tag>"
export KOBUILD_MANIFEST_SHA256="<manifest digest for this host>"
kobuild install kindle pocketbook
```

The installer selects files prefixed with `Linux-x86_64-`, `Linux-aarch64-` or `Darwin-arm64-` on GitHub. HTTPS requires a trusted manifest digest. The extracted tar uses unprefixed files. Unset `KOBUILD_MANIFEST_SHA256` when switching to a verified local tar with a different manifest.

#### Update and build

Install one or more of `kobo`, `kindle`, `pocketbook`, `android` and `kobo-tests`, or use `kobuild install --all`. Only `kobo-tests` and `--all` fetch the optional Kobo test runtime. To update, select the new release and its digest, then run `kobuild update`. Each install retains the selected families. The installer checks cached downloads, fetches changed archives and switches `current` only after extraction and link checks succeed. The archive cache and older installations remain under `KOBUILD_HOME`. Use a fresh build directory after moving or changing the SDK.

E-reader builds need Ninja, Git, Make, pkg-config, patch, host binutils for Autotools, GNU tar and standard shell tools. The tested Linux kit requires glibc 2.38 or newer, libstdc++, zlib and PCRE2-16. The Mac host archive includes GNU tar. Use a configured Kobalt OSS checkout with a matching font table. To prepare the table and dependency downloads before going offline, install Kobalt's desktop Qt build prerequisites and run `kobuild prepare` from that checkout. Alternatively, supply the matching table through `KOBALT_FONT_TABLE` and run `cmake -P dependencies/prepare-archives.cmake`.

```sh
kobuild build kindle
kobuild build kindle-softfp
kobuild archive kindle
kobuild build pocketbook
kobuild build pocketbook-armhf
kobuild archive pocketbook
```

For Kobo use `kobuild build qt5` or `kobuild build qt6`. For Android use `kobuild build android` with the [local Android prerequisites](#native-android-debug-apk). The Android component installs the build scripts only. Set `KOBUILD_BUILD_ROOT` to an absolute output directory under the checkout's `build/` to override the default `build/kobuild`. Keep both runtimes of each universal ZIP at the same source revision and build number.

#### Test the Kobo adapters

Run `kobuild prepare` once from Kobalt OSS. Use `kobuild test qt5 --build-only` or `kobuild test qt6 --build-only` to compile the ARM tests with the normal Kobo kit. These builds use separate directories under `$KOBUILD_BUILD_ROOT/tests`. They do not change the package configuration.

For execution, install `kobo-tests`. This also selects `kobo`. On Linux with `qemu-arm` on PATH, run the two test commands below. On Apple Silicon use `qemu-system-arm`, `cpio` and a trusted ARMv7 Linux kernel with built-in support for the QEMU virt board, initramfs, devtmpfs and PL011. Set `KOBUILD_ARM_KERNEL` to its absolute path before running the tests. This selects system QEMU on either host. For example, use the Debian armhf installer kernel from `images/netboot/vmlinuz` and verify its SHA-256 against the matching Debian installation image checksums. The kernel is separate from the SDK.

```sh
kobuild install kobo-tests
kobuild test qt5
kobuild test qt6
```

The test runner uses up to four jobs by default. It honors a smaller positive `CMAKE_BUILD_PARALLEL_LEVEL`. Set `CTEST_PARALLEL_LEVEL` to a positive integer to override the test job count. Each system guest can use up to 1 GiB of RAM plus QEMU overhead. Use `CTEST_PARALLEL_LEVEL=1` for a serial run.

System QEMU prepares the shared files once per suite and starts a fresh, headless guest for each test. It has no network or disk. The guest sees the test executable, fixture and asset paths, Qt libraries, plugins and test runtime. The runner removes its temporary RAM filesystem when the test ends. If you have a separate qemu-arm compatible runner, set `KOBUILD_ARM_RUNNER` to its absolute executable path. The runner receives the original CTest arguments and must supply its own runtime.

Both built-in runners use the pinned Linux cross loader and offscreen Qt plugin. A pass exercises application behavior with those libraries. Check the shipped packages separately on the intended firmware, especially the firmware 4 loader.

#### Compare ARM readers

Use `python3 tools/compare-packages.py reference.zip candidate.zip --readelf "$KOBUILD_HOME/current/host/bin/llvm-readelf" --report build/comparison.json` in Kobuild. Add `--hard-sdk` and `--softfp-sdk` with the installed target directories to check dependencies. Pass `--arm-text MEMBER REFERENCE_ELF CANDIDATE_ELF` for each reader to compare ARM, Thumb and data ranges. Supply the ZIP member name and the two matching unstripped files. The checker verifies each code section against its packaged copy. It reports changed byte counts only for matching mapping boundaries. A nonzero result requires review. Matching instructions alone cannot establish equal runtime behavior.

#### Validate a reader release

Use the pinned SDK images as the reference. Build the same Kobalt revision with the same build number, dependency versions, flags, font table and configuration in three separate build directories. Compare each native and container package with the reference and with each other. Record the SDK and image digests, host architecture, tool versions and package checksums. Identify emulated builds.

- Verify each ZIP and its extracted paths, permissions, ownership, links, metadata and assets. Check for host paths, host binaries and missing runtime files.
- Check the ELF architecture, float ABI, interpreter, library search paths, dependencies and exported symbols. Verify that the target runtime supplies the imported symbols and versions. For Kobo, check the bootstrap, hook entry points and reader separately. For Kindle and PocketBook, check both readers and all bundled libraries in each universal ZIP.
- Run the packaged builds with identical profiles. Confirm the selected runtime, open the same book, compare rendered pages, turn pages and check the saved text position after a system restart. Record the firmware and loader used. A failure shared with the reference is inconclusive.

A substitute loader cannot verify the stock Kobo Qt 5 loader. Kindle soft-float userspace tests and PocketBook hard-float link checks do not cover a full firmware restart. Report missing coverage per target. Investigate differences in code, data and packaging before accepting a release. Unexplained differences that could affect loading, linking or behavior block acceptance.

### Native CI artifacts

[Build native SDKs](.github/workflows/native.yml) runs on pushes to `develop` that change the native recipes, workflow or notices. Manual runs become available when the workflow is on the default branch. Branch and manual builds have read-only repository permissions and create temporary Actions artifacts. See [Version 2 releases](#version-2-releases) for tag builds.

Linux reads the six pinned images in [input.sh](native/input.sh) and saves the target files, Kobo test runtimes and Qt 6 sources in `reader-inputs` for one day. All three host jobs check those files and build LLVM and the Qt generators natively. None of the host jobs needs a container engine. Each job tests a fresh installation from its tar file. Each Linux runner builds a reader image from its matching tar and checks the installed manifest and component checksums offline.

| Actions artifact | Use |
| --- | --- |
| `kobuild-Linux-x86_64.tar` | Native Linux x86-64 SDKs |
| `kobuild-Linux-aarch64.tar` | Native Linux ARM64 SDKs |
| `kobuild-Darwin-arm64.tar` | Native Apple Silicon SDKs |
| `kobuild-readers.tar.gz` | Linux AMD64 reader image |
| `kobuild-readers-arm64.tar.gz` | Linux ARM64 reader image for ARM64 hosts including Docker Desktop on Apple Silicon |

These five artifacts expire after seven days. Anyone with access to the run's artifacts can download them. For a trusted run, compare the file's SHA-256 with the job log. Extract the host tar into an empty directory and use that directory as `KOBUILD_RELEASE` in [Install and build](#install-and-build). The tar preserves the executable bit on `kobuild`. Load the matching image with `docker load -i kobuild-readers-arm64.tar.gz` on Apple Silicon or `docker load -i kobuild-readers.tar.gz` on AMD64. The local tag is `localhost/kobuild:readers-<commit SHA>` on AMD64 and `localhost/kobuild:readers-<commit SHA>-arm64` on ARM64. A failed Mac build leaves the Linux tars and images available for testing.

### Prepare a local release

First prepare the standalone Qt 5 kit below. Use Python 3.9 or later with lzma support on the producer. Keep a separate components directory for each host. Run these commands from kobuild with a new output directory.

```sh
root="$PWD/build/components"
bash native/components.sh "$SDK" "$root"
for target in qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    bash native/prepare.sh "$target" build/device-work "$root" "$root/host" || exit 1
done
bash native/test-kit.sh "$root"
python3 native/release.py "$root" build/release 2.0.0-dev
python3 -B native/test-release.py
python3 -B tools/test-compare-packages.py
```

The manifest lists the host, families, revisions, sizes and checksums. The producer groups identical target files by the families that need them. The installer restores them as hard links. The archives include notices. Complete the [source and redistribution checks](NOTICE) before distribution.

### Build the reader image

Use the extracted Linux tar for the host CPU. On Apple Silicon with Docker Desktop, extract `kobuild-Linux-aarch64.tar` into `build/release` and run `CONTAINER_ENGINE=docker bash native/image.sh build/release readers`. The Darwin tar is for builds outside Docker. The `readers` image installs Kobo, Kindle and PocketBook together. The image build runs all three sets of Qt generators and checks the float ABI of a linked C++ program for each target.

```sh
CONTAINER_ENGINE=podman bash native/image.sh build/release readers
```

The default tag is `localhost/kobuild:dev-readers`. Pass a third argument to override it. To skip the build, load the [Actions export](#native-ci-artifacts) and use its local tag below. For a published release, use `ghcr.io/nicoverbruggen/kobuild:readers-<tag>`. Pin the image digest in CI. Android and Linux desktop builds use separate images.

Run the following from a configured Kobalt OSS checkout with the font table and dependency downloads prepared above. Use separate build directories for native and container builds. This rootless Podman example uses shared SELinux labels. The `:z` label persists on mounted files.

```sh
podman run --rm --network=none --userns=keep-id \
    -v "$PWD:/work:z" -v "$PWD/build/dependency-cache:/dependency-cache:z" \
    -e HOME=/tmp -e KOBALT_DEPENDENCY_CACHE=/dependency-cache \
    -e KOBALT_FONT_TABLE=/work/build/kobuild/font-metadata/bundled_font_data.inc \
    -e KOBUILD_BUILD_ROOT=/work/build/readers -e CMAKE_BUILD_PARALLEL_LEVEL=2 \
    localhost/kobuild:dev-readers bash -ec '
        for target in qt5 qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
            kobuild build "$target"
        done
        kobuild archive kindle
        kobuild archive pocketbook
    '
```

## Build native tools from source

These recipes are for SDK maintainers. If you have a host tar, start with [Install and build](#install-and-build).

### Standalone Qt 5 SDK

The recipe targets Apple Silicon macOS, Linux x86-64 and Linux ARM64. Use a native C++17 compiler and development headers, CMake 3.22 or later, Ninja, Python 3 for LLVM, Make, zlib development files, curl and tar with xz support. Docker or Podman supplies the target files once. Use a separate build directory per host and source revision. Choose a destination that does not exist yet.

The preparation scripts use the same engine selection as `build.sh`. Set `CONTAINER_ENGINE=podman` to select Podman explicitly. In Distrobox, a `podman` command that forwards to the host through `distrobox-host-exec` works for extraction. The scripts stream files through standard output. They do not mount the checkout during extraction.

```sh
export SDK="$PWD/build/native-nickel-qt5"
bash nickel-qt5/native/prepare.sh build/native-qt5 "$SDK"
```

Move the SDK anywhere before configuring a new build directory. The SDK includes the ARM compiler, linker, Qt generators and checks. The host needs CMake, Ninja, pkg-config, Git, Make, patch and standard shell tools. Linux needs GNU tar. Use paths without spaces for Autotools builds.

From a configured Kobalt OSS checkout with the matching `build/font-metadata/bundled_font_data.inc`, run the following command. It builds and checks the diagnostic ZIP without Docker.

```sh
bash "$SDK/bin/kobalt.sh" "$SDK" build/kobo-qt5-native
```

After changes to fonts or font inspection code, regenerate the table. To prepare it without Docker, use Kobalt's desktop Qt SDK with the `mac` or `linux` preset, `-DKOBALT_FONT_TOOL_ONLY=ON` and `-DBUILD_TESTING=OFF` in a separate build directory. Build the `kobalt-font-metadata` target. Pass the resulting `bundled_font_data.inc` as the third argument to `kobalt.sh`. If both tables exist, they must match.

### Native Kobo Qt 6, Kindle and PocketBook builds

These SDKs share the ARM compiler from the standalone Qt 5 SDK above. The Mac build uses Apple Silicon and the Xcode command line tools. The pinned Kindle and PocketBook images only run on Linux AMD64, so Docker on Apple Silicon needs AMD64 support for extraction. Once prepared, the tools run directly on the host.

From kobuild, set `SDK` as above and prepare the targets you need. Use a fresh install directory when changing the recipe. Keep the Qt source and build cache separate from the installed SDKs. Set `CMAKE_BUILD_PARALLEL_LEVEL` to limit compiler jobs.

```sh
export DEVICES="$PWD/build/native-devices"
for target in qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    bash native/prepare.sh "$target" build/devices "$DEVICES" "$SDK" || exit 1
done
```

Keep the installed directories together when moving them. Each target has its own `SHA256SUMS`, `links` and `sdk-id`. Use a tar archive that preserves hard links to avoid storing shared files twice. The Qt 6.5.2 tools serve Kobo. The Qt 6.8.3 tools serve both Kindle and both PocketBook targets.

From a configured Kobalt OSS checkout with the same font table as above, run the following commands. Set `KOBALT_FONT_TABLE` to use a different path to that table. Outputs stay under `build/native/<target>`. The archive commands need both runtimes from the same revision and build number.

```sh
for target in qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    bash "$DEVICES/bin/build.sh" "$target" "$SDK" "$DEVICES" || exit 1
done
bash "$DEVICES/bin/archive.sh" kindle
bash "$DEVICES/bin/archive.sh" pocketbook
```

### Native Android debug APK

Use Qt 6.11.3 desktop tools, JDK 21, Android platform 36, Build Tools 36.0.0, NDK 27.2.12479018 and platform tools. Set `QT_HOST_PATH`, `JAVA_HOME` and `ANDROID_HOME` on Linux or if the Mac defaults in [android.sh](native/android.sh) differ. OpenSSL needs Perl with FindBin and Time::Piece. Install unzip for the APK size check. Prepare the Kobalt dependencies and font table as above. Gradle also needs network access on the first run.

```sh
kobuild install android
kobuild prepare android
kobuild build android
```

The optional preparation step downloads the two Android ARM64 Qt archives pinned in [the Android manifest](android/manifest.json), verifies both and installs them under `$KOBUILD_HOME/android`. It leaves the desktop Qt kit, Android SDK and licenses untouched. The build checks the target libraries and plugins against [the pinned hashes](native/android-qt.sha256). A different Qt patch build or an extra SVG module can change the APK even when the displayed Qt version matches.

An explicit `QT_ANDROID_ARM64_PATH` takes precedence. Unset it to use the prepared kit. Without either, the Mac default is `$HOME/Qt/6.11.3/android_arm64_v8a`. Use a fresh output directory when changing kits. The build runs the Java checks, assembles the debug APK, runs the Gradle unit tests, checks 16 KiB alignment and verifies the signature. Release signing stays in the existing release workflow.

## Releases

### Version 2 releases

The [native workflow](.github/workflows/native.yml) builds all three host archives and both reader images for a version tag such as `v2.0.0-rc.1` or `v2.0.0`. The tag supplies the SDK version. These builds do not publish by default. Keep `KOBUILD_RELEASE_TAG` unset for test builds.

Before approving a release, [validate the reader packages](#validate-a-reader-release). For Android, compare the manifest, Java bytecode, resources and ARM64 libraries. Verify alignment and signing for the intended build type. Review [NOTICE](NOTICE) and verify redistribution rights and corresponding sources for every component. The checksums only verify the files supplied.

1. Set the repository variable `KOBUILD_SOURCE_BUNDLES` to the reviewed sources. Use one line per file with a lowercase SHA-256, a space and a public HTTPS archive URL. Use distinct filenames ending in `.tar.gz`, `.tar.xz`, `.tar.bz2`, `.tar.zst` or `.zip`. Keep each archive under 2 GiB.
2. Set the repository variable `KOBUILD_RELEASE_TAG` to the exact approved tag before pushing that tag. Only a matching tag push can run the publication job. Leave `KOBUILD_IMAGE_TAG` unset for a draft without Docker uploads. Set it to the same tag before the push only if the images and aliases may go public immediately. Clear both variables after the run. A manual dispatch does not publish.
3. Download the draft assets, verify `SHA256SUMS` and test installation on each host. Verify both image exports. If you enabled GHCR, check the published tags and both image architectures. Publish the draft only after validation succeeds. If publication fails after draft creation, check the draft and any tags already pushed before retrying. GitHub Releases and GHCR do not share a transaction.

Publication requires all three verified host archives and both reader images from the same run. The job checks each image against its Linux manifest and creates a draft with all three host tars, individual components, manifests, the launcher, installer, notices, reviewed sources and `SHA256SUMS`. The GitHub Release stays in draft even when the job pushes container tags to GHCR. A draft does not hide container tags or Actions artifacts. The release assets remain available independently of Actions artifact retention.

| GHCR tag for a stable release | Contents |
| --- | --- |
| `readers-v2.0.0` | Linux AMD64 and ARM64 image index with all six reader SDKs |
| `android-v2.0.0` | Pinned AMD64 and ARM64 Android image index from v0.8.0 |
| `linux-v2.0.0` | Pinned AMD64 and ARM64 desktop image index from v0.8.0 |

When image publication is enabled, stable tags also update `readers`, `android` and `linux`. Prereleases use versioned tags only. Update the [pinned indexes](.github/scripts/native-publish.sh) when adopting a new Android or desktop SDK. The versioned Android tag points to the existing SDK image. Only the local [Android image recipe](native/android.Dockerfile) adds the native launcher.

#### Test without publishing

Run the following checks on Linux. They use small fixture archives and local substitutes for GitHub CLI, Docker and curl. They need no credentials.

```sh
python3 -B native/test-release.py
bash .github/scripts/test-native-release.sh
```

To test a tag without publishing a release, keep `KOBUILD_RELEASE_TAG` unset. The workflow still uploads downloadable Actions artifacts, including the intermediate SDK inputs. Review their contents before pushing.

Test the downloaded host tar in a fresh installation. Install Kobo first, then add Kindle and PocketBook. Repeat `kobuild update` and check that it fetches zero component bytes. Move the installation, update `KOBUILD_HOME` and run `bash .github/scripts/native-probes.sh` from the matching Kobuild checkout. This verifies component checksums, all three sets of Qt generators, eight case-sensitive Netfilter header pairs and the float ABI for each of the six targets.

A `develop` build tests the real host kits and both reader images. The `publish` job stays skipped. If macOS cannot acquire a runner, retry just `macos-archives` while the one-day `reader-inputs` artifact is available. If it has expired, run the full workflow again.

#### Check a partial release

If the job stops after creating a draft, leave it unpublished. Check the draft assets against `SHA256SUMS`, then compare the versioned tags and any stable aliases with the workflow log. A package push may already have succeeded. Resolve any existing draft or conflicting tags before retrying. The workflow does not delete assets or roll back package tags.

### Legacy container releases

For other `v*` tags, GitHub Actions builds SDKs whose recipe folders changed. Tagged releases compare against the last successful release. Each SDK publishes after its own checks pass. A release such as `v1.0.0` names every SDK, for example `ghcr.io/nicoverbruggen/kobuild:nickel-qt6-v1.0.0`. Unchanged SDKs keep their previous image digest. Stable releases also update aliases such as `nickel-qt6`. Prereleases publish versioned tags only.

Use the manual target selector to rebuild an SDK, including after changes to shared files outside the recipe folders. Select a release tag to publish that rebuild. Publishing uses `GITHUB_TOKEN` with package write access.

## Android

The image includes Qt 6.11.3 Core, Gui, Widgets, Network and Sensors, matching Linux Qt host tools, JDK 21, Android API 36 and NDK 27.2.12479018. Both host architectures target Android 9 and later with the `arm64-v8a` ABI. There is no emulator or x86_64 Android target kit.

Local builds select the native host architecture by default. Set `ANDROID_HOST_ARCH=amd64` or `ANDROID_HOST_ARCH=arm64` to select it explicitly, including when using a remote container engine. A non-native host image needs emulation.

AMD64 uses Google's NDK and build-tools 36.0.0. ARM64 uses the checksum-pinned [NDK](https://github.com/HomuHomu833/android-ndk-custom) and [SDK](https://github.com/HomuHomu833/android-sdk-custom) community rebuilds recorded in `android/arm64/manifest.json`, with build-tools 36.1.0. The compiler reports LLVM base `r522817c`; its source revision is recorded in that manifest. These are rebuilt host tools, not official Google ARM64 Linux downloads. Qt host and Android libraries use official Qt binary archives; application builds never compile Qt.

`android/manifest.json` records the Qt binary and source archives with SHA-256 checksums, the command-line tools checksum and the SDK package selections. The installer checks every pinned archive before extraction. SDK package notices remain inside `/opt/android-sdk`; the installed package inventory is `/usr/share/doc/kobuild/android-packages.txt`. Building installs the selected SDK packages and accepts their Android SDK licenses. Review the [SDK terms](https://developer.android.com/studio#terms-and-conditions) before building or redistributing the image.

For an application with CMake Android presets, configure and build inside the image:

```sh
docker run --rm -v "$PWD:/work" -w /work/platforms/android \
    -e GRADLE_USER_HOME=/work/build/gradle \
    localhost/kobuild:android bash -euc \
    'cmake --preset android -DQT_ANDROID_SDK_BUILD_TOOLS_REVISION="$KOBUILD_ANDROID_BUILD_TOOLS"; cmake --build --preset android'
```

The image sets `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`, `ANDROID_NDK_ROOT`, `QT_HOST_PATH` and `QT_ANDROID_ARM64_PATH`. Application build outputs stay in the mounted checkout. Docker runs as root by default; Linux users can pass `--user "$(id -u):$(id -g)" -e HOME=/tmp` to keep output ownership. Mount a writable Gradle cache separately when reusing downloads. The image bundles the checksum-pinned Gradle distribution selected by Qt. Qt's wrapper uses its local archive in `/opt/gradle`, including with an empty mounted Gradle cache. The first APK build still needs network access for Android Gradle Plugin and application dependencies.

Use `KOBUILD_ANDROID_BUILD_TOOLS` in application presets or let Qt select the installed version. Use separate application output directories for different host SDKs. When changing SDK versions, regenerate the APK directory as well as the CMake configuration; Qt can retain an older build-tools revision in generated Gradle properties.

The ARM64 recipe is `android/Dockerfile.arm64`. Its installer and checks use Bash, jq, CMake and presets, without Python. The image sets `GRADLE_OPTS` to select its native `aapt2` and disable persistent Gradle daemons. Preserve these options when adding Gradle options; AGP otherwise downloads an AMD64 `aapt2` from Maven. SDK package metadata is generated during image production, so applications can run as an unprivileged user without modifying the SDK.

The SDK check starts the bundled Gradle through Qt's wrapper with a fresh cache, then compiles and links a Qt Widgets app with Network, Sensors, moc and rcc. It verifies the ARM64 output, 16 KiB ELF alignment and source archive checksums without running Android code. The ARM64 check also verifies that the compiler, Qt and SDK executables are ARM64. `./build.sh android` and CI also package a disposable APK, check its metadata and alignment, and sign and verify it with a temporary test key. That packaging check needs network access. Local Gradle downloads stay in the ignored `build/android-gradle-amd64/` and `build/android-gradle-arm64/` caches; CI saves separate caches for both architectures. Test projects, keys and containers are removed when checks finish. Release signing keys belong to the application's release workflow and are never inputs to this image.

CI builds Android on native AMD64 and ARM64 runners and publishes both into the same `android` and versioned `android-vVERSION` tags after both checks pass. Docker selects the matching host image when pulling. The image host architecture is separate from the Android `arm64-v8a` target ABI.

## Linux

The image includes Qt 6.11.3 for the Linux desktop with Core, Gui, Widgets, Network, Sql, Test, the private Gui headers and Qt's bundled libpng, plus GCC, CMake, Ninja and the OpenGL, EGL, xkbcommon and fontconfig development packages that Qt's CMake packages require. It does not include Qt Sensors. AMD64 and ARM64 hosts use the same recipe, `linux/Dockerfile`, and install the official Qt binary archives of their own architecture, the same ones the Android image uses as its host Qt. `linux/manifest.json` records them with SHA-256 checksums; the installer checks every archive before extraction. Qt is installed at `/opt/Qt/6.11.3/linux` on both hosts, and the image sets `QT_PATH` and `CMAKE_PREFIX_PATH` to it, so `find_package(Qt6)` needs no options.

```sh
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/work" -w /work localhost/kobuild:linux \
    sh -c 'cmake -S . -B build/linux -G Ninja && cmake --build build/linux && QT_QPA_PLATFORM=offscreen ctest --test-dir build/linux'
```

The SDK check builds, links and runs a Qt Widgets program headless with the offscreen platform. It checks simulated input, SQLite, resources and libpng, and the checksums of the Qt source archive in `/usr/src/kobuild/linux/`. The installer and check use Bash, jq and CMake, without Python.

## Kindle

The `kindle` target matches Kobalt's `kindle` CMake preset. It uses KOReader's `arm-kindlehf-linux-gnueabihf` toolchain and targets ARMv7 hard float with glibc 2.20. The SDK image runs on Linux AMD64. ARM64 build hosts need AMD64 container emulation.

For local development on Paperwhite 3 and Oasis 2 firmware 5.16.2.1.1, run `./build.sh kindle-softfp`. This builds `localhost/kobuild:kindle-softfp` with the `arm-kindlepw2-linux-gnueabi` compiler. It reuses the host Qt tools and builds the ARM libraries for the soft-float calling convention. The published image uses the `kindle-softfp` target name.

The SDK includes Qt 6.8.3 in `/sdk/qt`, matching Qt host tools in `/sdk/qt-host`, OpenSSL in `/sdk/openssl`, zlib in `/sdk/runtime` and FBInk in `/sdk/fbink`. The SDK check builds and links a Qt program, checks the Qt plugins, and verifies the ARM ABI and glibc symbol versions.

For shared builds, use a published `ghcr.io/nicoverbruggen/kobuild:kindle-vVERSION` image and pin its digest. `./build.sh kindle` builds the local test image.

The GCC 14.4.0 runtime libraries (`libstdc++.so.6`, `libgcc_s.so.1` and `libatomic.so.1`) come from the [KOReader toolchain release](https://github.com/koreader/koxtoolchain/releases/tag/2026.08) pinned in `kindle/manifest.json`. The SDK includes GNU GCC sources, the KOReader build recipe, the exact crosstool-NG revision with its GCC patches, the embedded build configuration, and the GPL and GCC Runtime Library Exception texts. `kindle/gcc-runtime-sources.json` pins these source archives and binds them to the compiler archive checksum. The remaining Kindle recipe inputs and patches are in `/usr/src/kobuild/kindle`.

To export the GCC runtime source bundle, set `SDK_IMAGE` to the SDK image that supplied the libraries and run:

```sh
docker run --rm --platform linux/amd64 --entrypoint tar "$SDK_IMAGE" \
    -C /usr/src/kobuild/kindle -cf - gcc-runtime > kindle-gcc-runtime-sources.tar
```

## PocketBook

Run `./build.sh pocketbook-armhf` for the Verta PB635. This AMD64 image combines PocketBook’s Rockchip 6.12 compiler, sysroot and InkView with the pinned ARM hard-float Qt 6.8.3 image. The build downloads and verifies `SDK-RK-6.12.tar.gz` in `build/pocketbook-armhf/`. The SDK check links Qt and InkView and verifies the ELF loader.

Run `./build.sh pocketbook` to build the Linux AMD64 SDK. It targets ARMv7 soft-float firmware with the `arm-pocketbook-linux-gnueabi` toolchain, Qt 6.8.3 and InkView. The SDK check links a Qt Widgets application with InkView and checks its ARM loader.

## Sources and licenses

The Qt6 image includes its prepared Qt source and build scripts in `/usr/src/kobuild/nickel-qt6-source.tar.xz`. The Android image includes its matching Qt Base and Qt Sensors source archives in `/usr/src/kobuild/android/`. The exact source revisions of some components inherited from NickelTC in the Qt5 image remain unverified.

Scripts use [MIT](LICENSE). See [NOTICE](NOTICE) and [Qt patch notices](nickel-qt6/source/NOTICE) for third-party terms and sources.

The production kit uses the pinned B288 InkView headers and library. To host the inputs, run `sh pocketbook/prepare.sh` and copy the five verified files from `build/pocketbook/` to one directory on the download server. Keep their filenames. Set `POCKETBOOK_INPUT_BASE_URL` to that directory’s URL locally or as a GitHub Actions repository variable. An empty value selects the pinned upstream URLs. Both sources use the same SHA-256 checks.

The image also contains KOReader’s versioned headers and export stubs under `/opt/pocketbook/inkview-fixtures`. Use `kobuild-check-inkview 519 path/to/app path/to/platform-plugin.so` inside the SDK to check strong imports from the production InkView library against SDK 5.19. The SDK smoke test runs this check on its Qt executable. Use 505, 514 or 517 to identify older missing exports, or 610 and 611 for newer targets. The stubs are for inspection and linking only. Stock firmware tests must cover the loader, glibc, event codes, framebuffer and library interactions.
