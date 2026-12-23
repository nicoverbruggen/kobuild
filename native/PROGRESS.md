# Native device builds

## Linux AMD64 validation

The Linux comparison uses Kobalt OSS `develop` at `76f63e8b`, build 2217, for both the candidate and the pinned image. The Mac measurements below used a different Kobalt revision. Do not compare their timings as a host benchmark.

The host is a Ryzen 7 5800X3D with 32 GB of memory. Native tools run in an x86-64 Fedora Distrobox with GCC 16.2.1, CMake 4.3.0 and Ninja 1.13.2. Rootless Podman 6.2.1 runs on the host. The build limits are 12 native jobs, 10 container jobs and 6 native dependency jobs. Heavy builds run one at a time.

The Qt 5 recipe verified the Qt 5.2.1 and LLVM 20.1.8 downloads (46,380,984 and 147,242,952 bytes). GCC 16 processed only the first item in Qt 5.2's GNU `foreach` loop. A three-item probe returned 1 instead of 6. The host build now selects Qt's portable loop. All three generators reported 5.2.1 and the generated meta-object revision was 67. The relocated SDK passed 4,808 checksums and the C, C++ and Qt probes with the original preparation tree moved aside.

The Qt 6.5.2 and 6.8.3 generators ran after relocation. Both QtCore libraries have SONAME `libQt6Core.so.6`. The two `moc` executables use the bootstrap library. `rcc` and `uic` resolved the matching library relative to their own location. All five additional target manifests and both generator manifests passed. The pinned Linux SDK generated the font table with SHA-256 `30a024c0997b1cfc798eca8728199537fc136e6a7cbfcc47388e34c4c9b33642` before the timed runs.

### Linux baseline

Times are seconds for clean, edited and unchanged runs in that order. The clean build includes application dependency compilation. The source archives were already cached. The native PATH contained neither Docker nor Podman. The reference scripts used the host Podman engine with user ID mapping and shared SELinux labels on the mounts. Peak memory in MiB measures maximum process RSS on the host and the build cgroup in the reference image. These have different scopes.

| Target | Native seconds | Pinned image seconds | Native peak | Image peak |
| --- | --- | --- | ---: | ---: |
| Kobo Qt 5 | 144.29 / 4.47 / 2.38 | 162.14 / 10.37 / 5.36 | 411 | 4026 |
| Kobo Qt 6 | 230.03 / 4.64 / 2.52 | 224.30 / 11.91 / 4.97 | 540 | 5832 |
| Kindle hard-float | 211.94 / 10.26 / 2.69 | 196.04 / 10.84 / 4.92 | 425 | 4265 |
| Kindle soft-float | 209.23 / 10.18 / 2.69 | 197.72 / 10.86 / 4.96 | 426 | 4018 |
| PocketBook soft-float | 209.02 / 10.11 / 2.67 | 194.49 / 12.16 / 6.10 | 426 | 4133 |
| PocketBook hard-float | 208.56 / 10.06 / 2.61 | 203.56 / 11.78 / 6.05 | 424 | 4521 |
| Android ARM64 | 143.54 / 24.36 / 9.09 | 214.27 / 27.12 / 12.32 | 2190 | 7607 |

The first Android time includes a resumed dependency build after the Fedora Perl installation lacked FindBin and Time::Piece. The local run used Perl, JDK 21, Qt 6.11.3, NDK 27.2.12479018 and Build Tools 36.0.0 from the pinned image `sha256:d42aac6284da20c197d8ebcd9e17629e6e47842e5d00279523e3abb91cc95d5e`. Both debug APKs passed v2 signature and 16 KiB alignment checks and all 27 Gradle tests. The native APK used 155,882,098 bytes. The reference used 268,396,892 bytes, including over 112 MB outside the compressed entries. Of 102 entries, 99 matched. The differences were classes3.dex, libcrypto_3.so and the debug reader. Both readers contained build paths.

Both Kobo builds used `RelWithDebInfo`, diagnostics enabled and application tests disabled. The edit touched the generated `embedded_resources.h`. The Qt 5 image digest is the same as the Mac run. Qt 6 used `sha256:0e9ff2d3afe09f963031204e53184bcafeeac5e0a47deb157b192db1438d557c`.

Each Kobo comparison found 250 identical entries. The bootstrap, its installer archive, the reader and its manifest differed. The file lists, modes, installer ownership, assets and release fields matched. The reference readers contained build paths. The native readers did not. The native Qt 6 libraries dropped the build SDK RUNPATH. Both native bootstraps omitted the direct loader dependency. The ELF flags still specify hard float. All strong imports resolved in the pinned runtimes. Qt 6 needed ten indirect library dependencies from the full reference image for this check.

Clang and GCC differed in C++ exports and compiler-generated imports. The named C exports matched. The GCC builds used fortified functions and stack checks missing from the first Clang builds. Review these differences before acceptance.

Both Kindle runtimes passed the loader and float ABI checks. The edit touched `build_info.h`. Assembling the native universal ZIP took 3.65 seconds. The comparison found 291 identical entries, including the bundled libraries, assets and launchers. Ten compiled files and the build metadata differed. All strong imports resolved. Both native readers and device info tools used RUNPATH instead of RPATH for `$ORIGIN/../lib`. The loader search order needs to match the reference.

Both PocketBook runtimes passed the existing package checks. The edit touched `build_info.h`. Assembling the native universal ZIP took 2.81 seconds. The comparison found 295 identical entries. Both readers and both platform plugins differed. Three soft-float libraries had identical bytes but gained owner-write permission. The native hard-float reader had a RUNPATH to the soft-float directory. The pinned preset disables RPATH. All application symbols resolved. Both checks lack some indirect InkView dependencies, including `libhwconfig.so`.

The Kindle and PocketBook image digests are recorded in `native/input.sh` and matched Kobalt's pins. The native builds used Release mode for both families.

### Linux component release

The private 2.0.0-dev.2 test release installs one LLVM 20.1.8 host kit. The Qt 5.2.1, 6.5.2 and 6.8.3 generators are separate components. Kindle and PocketBook each installed in an empty directory, moved to another path and built both ABIs without any Kobo SDK. Each used only the Qt 6.8.3 generator kit. The Kobo installation passed the Qt 5 compiler, linker and generator probes after relocation.

The first package omitted an empty directory referenced by a NickelTC documentation symlink. Installation stopped before activating it. The corrected producer keeps empty directories and groups shared data by family. All installed checksums passed. A repeat update downloaded zero component bytes. A real update that changed only the Qt 6 component transferred 16,858,116 bytes. The local installer tests cover a single changed target, a corrupt archive, an incorrect manifest pin, an interrupted switch, relocation, reproducible fixture archives and an independent Android installation.

| Selection | Archive bytes | File bytes before filesystem overhead |
| --- | ---: | ---: |
| Kobo | 56,635,348 | 224,087,560 |
| Kindle | 62,789,104 | 236,565,763 |
| PocketBook | 62,712,368 | 258,649,125 |
| Android scripts only | 6,904 | 17,478 |
| All families | 122,804,944 | 498,572,738 |

The full release transferred 117.12 MiB of component archives. The installed directory measured 498,585,897 bytes (475.49 MiB apparent size), counting hard links once. The cache keeps the compressed archives separately. File sizes in the table exclude directories and symlink text. The Android tools, host prerequisites and Kobalt caches are separate. The extracted Android tools used 3,208,218,051 bytes. The Fedora perl-core installation downloaded 26 MiB and added 68 MiB according to DNF.

The times below use the same method as the baseline. The slim images use Debian trixie-slim with CMake 3.31.6. They run with no network. The Qt 5 image build resumed a partial dependency set after adding binutils for the Autotools linker check. The ARM drivers use LLD.

| Target | Local seconds | Slim image seconds | Local peak | Image peak |
| --- | --- | --- | ---: | ---: |
| Kobo Qt 5 | 150.94 / 4.49 / 2.42 | 160.61 / 5.89 / 2.97 | 411 | 1506 |
| Kobo Qt 6 | 218.05 / 4.62 / 2.42 | 249.14 / 6.22 / 3.24 | 543 | 2389 |
| Kindle hard-float | 211.94 / 10.48 / 2.77 | 232.46 / 10.80 / 3.23 | 427 | 2227 |
| Kindle soft-float | 211.32 / 10.09 / 2.70 | 235.55 / 10.90 / 3.25 | 426 | 2190 |
| PocketBook soft-float | 219.89 / 10.52 / 2.87 | 228.07 / 10.83 / 3.26 | 426 | 2154 |
| PocketBook hard-float | 222.12 / 10.32 / 2.66 | 229.92 / 10.72 / 3.21 | 425 | 2180 |
| Android ARM64 | 158.48 / 24.03 / 9.21 | 177.09 / 26.37 / 10.21 | 2159 | 4854 |

The Android image adds the launcher to the pinned full Android SDK. The size goal for Linux images covers the e-readers only. Local Android used Fedora Perl. The 19 Kobalt source and font archives occupied 145,925,551 bytes and Gradle used 770,534,575 bytes. The installed `kobuild prepare` command generated the same font table as the pinned desktop image with the Linux Qt 6.11.3 host kit.

Both local and slim Kobo packages matched 250 entries in each pinned ZIP. The four differing entries were the two compiled libraries and the two files that contain their data or hashes. The hook, named C exports, installer ownership, permissions and all required runtime symbols passed. Both targets use the pinned GCC defaults for stack protection and fortification. The exact fortified calls still differ between Clang and GCC. Qt 6 omits the reference SDK RUNPATH.

The local and slim Kindle ZIPs each matched 291 entries in the pinned ZIP. The ten compiled files and build metadata differed. Each PocketBook ZIP matched 298 entries. Only the two readers and two platform plugins differed. The local universal ZIPs took 3.64 seconds for Kindle and 2.91 for PocketBook. The image times were 6.05 and 6.40 seconds. Both families now match the pinned search paths, float ABIs, permissions and runtime launchers. The Qt version tag changed from a GCC copy relocation to a versioned import. The runtime supplies it. The Rockchip sysroot supplied all hard-float InkView dependencies. The pinned PocketBook soft-float SDK lacks some indirect dependencies of InkView on both sides of the comparison. All strong application imports resolved. The pinned, local and slim PocketBook readers and platform plugins passed the pinned InkView 5.19 export check. LLD with as-needed linking omitted unused direct dependencies on libdl, libm and libpthread in some executables or plugins. The Kindle device information helper also omitted Qt Widgets. No candidate added a new direct dependency.

Podman exported compressed layers locally with `save --format docker-dir --compress`. They totaled 186,804,288 bytes for Kobo, 195,187,018 for Kindle and 196,952,254 for PocketBook. These figures include the base system and build tools. Each of the original three images contained both targets for one family. The base image index is pinned. Its Debian package repositories can change between builds.

The first Qt 6 adapter run failed three tests. Qt 6.5.2 hides metatype descriptors under Clang. The fake Nickel test executables contained local symbols for Volume, KeyboardFrame and KeyboardReceiver. The runtime lookup needs exported symbols. The Kobo Qt 6 recipe now selects the GCC visibility and checks a compiled descriptor before packaging. The pinned, local and slim builds each passed all 16 Qt 5 and 14 Qt 6 tests. The local and slim runs compiled the tests with their respective SDKs and used the pinned images for QEMU, the Linux test loader and the SQL and offscreen plugins. This does not test the firmware loader. All seven original image SDK checks passed.

The Android launcher produced a 155,865,714-byte local APK and a 155,832,768-byte image APK. Both passed v2 signing, 16 KiB alignment, Java folder checks and 27 Gradle tests. The manifests, resources and ARM64 library lists matched the pinned APK. The image matched 100 of 102 entries. The local run matched 99. Only the local classes3.dex differed. All 6,891 decoded instructions matched and the changed string contained generated class metadata. OpenSSL differed in build time and binary layout. The local and reference libcrypto text sections had the same size and opcode sequence. The reader no longer embedded the checkout path. All named function additions and removals in the unstripped readers were Cortex-A53 linker workarounds. The only function size change was in local Qt resource cleanup. The local resource compiler stored the asset manifest uncompressed. The decompressed contents matched. These are debug builds with no release signing.

Two fresh target extractions in opposite orders initially gave identical content hashes but different modes. Preparing one target first could change the permissions of another through a hard link. The release step now shares files by both content and mode. Repeating the two extractions with the same host binaries produced identical checksums for all 18 archives, the manifest and both installer files. This checks packaging reproducibility. It does not check independent LLVM or Qt source compilations. The final change preserved all six SDK file hashes. It changed only write permissions on PocketBook headers and three linker scripts. The application timings above precede that change. All final images installed successfully and each e-reader compiler linked a probe with the expected float ABI.

### Combined Linux reader image

The `readers` image installs all six targets together. Its compressed layers totaled 284,984,143 bytes (271.78 MiB). Podman reported 780.02 MiB unpacked. The three family images used 355.44 MiB compressed when counting the two shared layers once. Combining them saved 83.66 MiB (23.5%) for the full set. Android remains separate.

One offline Podman run verified the SDK checksums, built all six targets and packaged the four ZIPs in 1,338 seconds. All four passed ZIP integrity checks. The table counts matching entries by content and file metadata, including the files inside the Kobo installer archives.

| Package | Entries | Matched pinned GCC build | Matched previous family image |
| --- | ---: | ---: | ---: |
| Kobo Qt 5 | 254 | 250 | 251 |
| Kobo Qt 6 | 254 | 250 | 251 |
| Kindle universal | 302 | 291 | 299 |
| PocketBook universal | 302 | 298 | 300 |

Compared with the pinned builds, file lists, permissions, assets and launchers matched. The differences were compiled files, archives containing them and checksum metadata. No target added a direct runtime dependency. All strong application imports resolved. The PocketBook soft-float SDK lacked the same 11 indirect InkView libraries on both sides. The reader and platform plugin passed the pinned InkView 5.19 check.

Compared with the family images, only the six reader binaries, their checksum metadata and the Kobo installer archives changed. The extracted Kobo bootstraps were identical. The tar headers differed in modification time and checksum. Each reader retained its size, dynamic symbols, float ABI and library search paths. The only differences in printable ASCII strings of at least six characters in `.rodata` were build timestamps and cache keys in two libunibreak source paths. Bytes in `.text` also changed. These checks do not establish binary reproducibility or device compatibility.

### Native CI rehearsal on Linux x86-64

The local run extracted eight inputs from the pinned reader images with Podman. With the container engine disabled for archive production, the Linux job reused the LLVM and Qt build trees. It packaged 18 components, the installer, the manifest and checksums into a 122,849,280-byte tar. A new installation passed the component checksums, Qt 5 compiler and Qt probes, nine generator version checks and all six ARM link checks. The installer tests also passed with a symlinked temporary directory.

The image job used that Linux tar as its only SDK input. The gzip-compressed image export measured 299,591,700 bytes (285.71 MiB). This measures the complete `save` stream with `gzip -1`. The earlier 271.78 MiB figure counts the compressed layers in a local Docker directory export. After a reload, the image ID matched and the manifest and installed files passed the offline checksum checks. The CI rehearsal did not repeat the Kobalt application builds.

### Hosted CI and release checks

[GitHub Actions run 51193317892](https://github.com/nicoverbruggen/kobuild/actions/runs/51193317892) tested `ec0a1b3` on `develop`. Linux prepared the inputs in 3 minutes 2 seconds. The Linux x86-64 job built, installed and checked the archive in 49 minutes 27 seconds. The Docker job downloaded that archive and built, verified and exported the reader image in 1 minute 2 seconds.

The first macOS job timed out in the queue. A retry of just that job picked up a `macos-26` runner after about 10 minutes and reused the original inputs. The [Apple Silicon job](https://github.com/nicoverbruggen/kobuild/actions/runs/51193317892/job/158150979054) took 1 hour 5 minutes 28 seconds on the runner. It built the host tools, installed the SDKs from the tar and passed the checksum, Qt generator and ARM compiler checks. All four jobs passed.

| Artifact | Bytes | MiB |
| --- | ---: | ---: |
| `kobuild-Linux-x86_64.tar` | 125,347,840 | 119.54 |
| `kobuild-Darwin-arm64.tar` | 118,963,712 | 113.45 |
| `kobuild-readers.tar.gz` | 304,366,333 | 290.27 |

These figures measure downloads from Actions. The Docker export includes the base system and build tools. All three downloads fit the [size targets](PLAN.md#size-targets).

All three downloads matched the SHA-256 digests from Actions. The release checks used the installer from `ec0a1b3` to validate the original tars and a sample source archive to test the source check. Podman loaded the downloaded image and verified its version and Linux manifest offline. Both manifest digests matched the generated release notes.

On Linux, the updated installer read both sets of components from the flat release directory. Each installation added Kindle and PocketBook after Kobo, verified all component checksums and fetched zero component bytes on update. The installed trees used 489.94 MiB for Linux and 469.06 MiB for macOS, excluding the archive cache and counting hard links once. Only the Linux host binaries ran locally. All nine Qt generators and six ARM link probes passed.

Comparing the installed reader directories found eight missing Linux Netfilter headers per Mac target. Each had a second header with the same spelling in a different case. The remaining differences were the Mac GNU tar link and 18 generated indexes. The Mac extraction now gives the uppercase headers separate filenames and maps their original names through a relative Clang overlay.

The Linux rehearsal verified all 48 header pairs against the pinned input streams. With the Mac header layout and Linux host tools, the SDK passed repackaging, installation, relocation and checksum checks. All six ARM link probes passed. Preprocessing each of the 96 headers produced the same output as the Linux original. Repeat the checks on Apple Silicon with an archive built after the fix.

The [release workflow](../README.md#version-2-releases) was tested locally after that commit. Actionlint passed. The installer tests used small archives for both host layouts. A separate test with the real Linux components installed Kobo, added Kindle and PocketBook, verified all component checksums and fetched zero component bytes on update. The documented tar installation also ran separately. Podman built the reader image with a simulated `v2.0.0-rc.1` tag and checked its version, manifest and six ARM targets.

A second Podman run exercised the release checks with a simulated `v2.0.0` tag, real Linux components, a small Mac fixture and a sample source archive. The test removed the original image, loaded the exported copy, checked its manifest against the Linux download, verified `SHA256SUMS` and compared the manifest digest with the generated release notes.

The offline publication tests used substitute commands for GitHub CLI, Docker and curl. They checked the tag and source requirements, a moved tag, stable and prerelease package names and a failed package upload. The failure left the simulated release in draft. These tests did not create a release or publish packages.

### Remaining checks

The full Kobalt package comparison covers native Linux AMD64. The hosted macOS job tested the SDKs. Repeat the Kobalt package comparison with the new Apple Silicon archive. Linux ARM64 still needs a native build and validation. The Linux host tools require glibc 2.38 or newer. The old Qt 5 firmware loader limitation below and the missing indirect PocketBook soft-float runtime dependencies remain open. No physical devices were used.

Actions transferred the Linux tar between jobs. Verify selective HTTPS downloads from GitHub Releases and package pulls separately after an approved publication. Keep the existing images and CI until a separate Kobalt launcher change is approved. Before publication, verify the corresponding sources and notices described in [NOTICE](../NOTICE). This includes NickelTC provenance, the PocketBook InkView inputs and the Rockchip vendor SDK. The local archives are not a complete source distribution. Nothing was published.

## Apple Silicon prototype

Kobalt OSS `21de2d26`, build 2211, version `v1.0-nightly.2211`. The host was an Apple M4 Pro with 24 GB of memory. See the [build commands](../README.md#experimental-standalone-qt-5-sdk) and [Apple Silicon handoff](HANDOFF.md).

The Qt 5 run used `RelWithDebInfo`, verbose diagnostics and disabled application tests. The SDK and Kobalt's `cmake/sdk-image.sh` used the same target image, `ghcr.io/nicoverbruggen/kobuild@sha256:27861f48f6fb92e106f2cd0d5b99a1a9d893b9bb95f391fc8940bbb7f6b55317`.

## Results

The Mac built both Kobo diagnostic ZIPs, the Kindle and PocketBook universal ZIPs and the Android ARM64 debug APK. Docker supplied target files during preparation and ran the comparison builds. The native builds used local tools, standalone target files, cached source downloads and a matching generated font table. The Mac and Linux generators produced identical font tables. The Docker service remained available to another project. The Qt 5 isolation test excluded the Docker client and used an unavailable socket.

### Timing

Single runs in seconds. Native builds used eight jobs and up to four dependency jobs. Containers used four jobs. Clean runs include configuration, compiling dependencies and packaging. They exclude SDK preparation, source downloads and font preparation. The edited Kobo runs touched `embedded_resources.h`, rebuilt `install.c`, linked and repackaged. Unchanged runs include validation. Host memory is peak process RSS in MiB. Container memory is the cgroup peak for the whole run. These figures measure different scopes.

| Target | Mac clean | Container clean | Mac edit | Mac unchanged | Container unchanged | Mac peak RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Kobo Qt 5 | 74.15 | 154.34 | 4.78 | 2.10 | 1.82 | 535 |
| Kobo Qt 6 | 100.43 | 219.12 | 4.81 | 2.12 | 1.56 | 621 |
| Android debug | 139.14 | 176.87 | 18.14 | 6.44 | 10.92 | 2224 |

These comparisons used Linux ARM64 containers. The existing Qt 5 image still runs x86-64 Qt generators. With compiled dependencies cached and application output empty, Kobo Qt 5 took 43.98 seconds on macOS, 117.56 seconds in the ARM64 container and 273.5 seconds in the emulated AMD64 container. The last result cannot predict native Linux AMD64 performance. Container memory peaked at 2.06 GiB for that cached ARM64 run, 3.03 GiB for the clean Qt 6 run and 3.20 GiB for Android.

The Kindle and PocketBook measurements include runtime staging and validation. The edited runs touched `build_info.h`, which rebuilt four application source files. The container comparison samples one ABI per family because both existing images require AMD64 emulation on Apple Silicon. The Mac used the installed SDKs without a container. Combining both ABIs and writing the ZIP took an additional 4.84 seconds for Kindle and 4.65 seconds for PocketBook.

| Runtime | Mac clean | Emulated clean | Mac edit | Mac unchanged | Emulated unchanged | Mac peak RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Kindle hard-float | 90.63 | 515.22 | 5.05 | 2.53 | 3.02 | 514 |
| Kindle soft-float | 88.11 | | 5.05 | 2.54 | | 518 |
| PocketBook soft-float | 88.07 | 493.16 | 5.07 | 2.57 | 4.13 | 515 |
| PocketBook hard-float | 89.09 | | 4.93 | 2.44 | | 511 |

The emulated containers peaked at 2.66 GiB for Kindle and 2.65 GiB for PocketBook.

The Android clean run and first unchanged run (11.58 seconds) preceded the APK packaging fix. The table shows the edit and subsequent unchanged run after the fix.

### Footprint

Sizes use MiB of logical file data and gzip-compressed tar streams. The baseline includes macOS and its command line developer tools. The Qt 5 SDK includes ARM-only LLVM 20.1.8, LLD, Qt 5.2.1 generators, GNU tar, target headers, libraries, startup objects and notices. Sharing libLLVM and retaining only required components reduced the untrimmed 251.1 MiB SDK to 133.4 MiB. Complete CMake 4.5.1, Ninja 1.13.2 and pkgconf 3.0.11 installations add 71.0 MiB. Together they use 204.3 MiB installed and 68.4 MiB compressed.

The Qt 5 preparation cache occupied 3.37 GiB on disk, including 189 MiB of source archives. Image caches, build trees, Kobalt dependencies and the optional desktop Qt installation used for font regeneration are separate. The first round of Qt 5 comparisons alone used 10.9 GiB of disposable storage.

| Component | Installed MiB | Compressed MiB |
| --- | ---: | ---: |
| Kobo Qt 5 SDK, including the shared compiler | 133.4 | 47.6 |
| CMake, Ninja, pkgconf | 71.0 | 20.8 |
| Qt 6.5.2 generators and QtCore | 5.6 | 2.3 |
| Qt 6.8.3 generators and QtCore | 5.8 | 2.2 |
| Kobo Qt 6 | 74.5 | 23.7 |
| Kindle hard-float | 89.2 | 29.3 |
| Kindle soft-float | 88.0 | 28.9 |
| PocketBook soft-float | 98.7 | 30.6 |
| PocketBook hard-float | 87.0 | 27.1 |
| All e-reader targets and prerequisites, counting shared files once | 538.0 | 182.2 |

Each component row measures a separate directory. Installing the five additional targets together takes 333.6 MiB installed and 113.8 MiB compressed. The preparation step strips debug data from each copy of `libgcc.a` and hard-links byte-identical data files. For example, the Kindle and PocketBook hard-float targets share Qt libraries. The full set exceeds the 300 MiB installed and 100 MiB compressed goal. Selecting only the required targets saves more space than removing individual header files.

Android uses the existing Qt, Android and Java installations. The desktop and Android Qt SDKs, JDK, NDK, platform 36, platform tools and build tools occupied 4.80 GiB in total. The shared Gradle cache used another 746 MiB. These are full installed tool directories. The scripts do not redistribute them or require a second copy.

### Download comparison for kobuild 2.0

For the [2.0 plan](PLAN.md), a single xz-compressed tar stream of the two installed Mac SDK directories measured 118,876,612 bytes (113.37 MiB). This includes LLVM, the Qt generators and all six e-reader targets. The installed files occupy about 467 MiB. Both figures exclude CMake, Ninja, pkgconf and Android. The test preserved hard links and used `xz -T 2 -6`. Separate release archives and slim Docker images remain unmeasured.

The six pinned e-reader images required 4,693,970,429 bytes (4.37 GiB) of compressed registry layers, counting each digest once. The comparison used Linux ARM64 for Kobo and Linux AMD64 for Kindle and PocketBook. Docker layer histories indicated about 11.31 GiB unpacked after counting shared base layers once. The images also include the Linux environment and source archives that the native SDK measurement excludes.

### Compatibility

After cleanup, all 33,484 entries in the six SDK and two Qt host tool checksum manifests passed verification. Both Kobo ZIPs, both universal ZIPs and the APK passed archive integrity checks. All seven CMake caches recorded build 2211 from the same unmodified Kobalt commit.

- Both pinned Kobo Qt 5 container architectures passed SDK checks. All 16 Linux ARM adapter tests passed with the container build. The native Qt 5 package matched all 238 manifest entries and the container assets. The stripped reader was 13,356,628 bytes against 14,495,104 bytes with GCC. Clang changed the C++ symbol set. No named entry point was missing. The bootstrap no longer listed the loader as a direct dependency.
- The Qt 5 compiler probes covered C, C++17, NEON, Thumb-2, hard-float calling conventions, exceptions, allocation, Qt private headers and code generation. The linked imports matched the SDK runtime. Both native libraries passed relocation checks with the Linux test loader. Under QEMU the glibc 2.19 loader crashed on the native and container builds and even on a C probe. This remains unresolved.
- Reinstalling the same Qt 5 build produced identical file manifests and SDK IDs after stripping GNU tar under its final filename. The earlier temporary filename changed its ad hoc signature and invalidated the dependency cache.
- Kobo Qt 6 uses Qt 6.5.2, EGL, GLES and XKB. Its package checks verify the hook, archive layout and ownership. The native audit checks the ARM ABI and rejects imports above the firmware's GLIBCXX 3.4.29 and glibc 2.35 baselines. Both packages passed all 238 manifest checks. Assets and named entry points matched. The reader shrank from 14,668,612 to 13,916,084 bytes. As on Qt 5, the C++ symbol sets differ and the bootstrap omits the direct loader dependency.
- Kindle and PocketBook use Qt 6.8.3. The Mac builds use the original target libraries and separate hard-float and soft-float sysroots. Both universal archives passed ZIP integrity checks. Packaging checks do not prove compatibility with real displays, storage, power services or firmware.
- The Android debug APK passed signature verification. All 24 native libraries used the arm64-v8a directory. The Mac Qt deployment included Qt SVG and its icon and image plugins, three more libraries than the container. The Java folder checks and all 27 Gradle unit tests passed. The Mac used Android Build Tools 36.0.0 and the ARM64 container used 36.1.0. No release credentials were used.
- The first Android header edit left a 112,567,952-byte gap in the APK. When unused ZIP space exceeds 8 MiB, the launcher now requests fresh Gradle packaging and verifies the signature. The fixed edit and repeat both produced 156,488,643-byte APKs.

The Mac prototype predates the [2.0 comparison](PLAN.md#acceptance-criteria). These Mac tests did not cover physical devices. No SDK distribution, license clearance, CI migration or release is part of this experiment.
