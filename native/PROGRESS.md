# Native device builds on Apple Silicon

Kobalt OSS `21de2d26`, build 2211, version `v1.0-nightly.2211`. The host was an Apple M4 Pro with 24 GB of memory. See the [build commands](../README.md#experimental-standalone-qt-5-sdk) and [SER5 handoff](HANDOFF.md).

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

Native Linux AMD64 validation and the full [pre-2.0 comparison](PLAN.md#acceptance-criteria) remain open. These Mac tests did not cover physical devices. No SDK distribution, license clearance, CI migration or release is part of this experiment.
