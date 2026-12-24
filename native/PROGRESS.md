# Native device builds

## ARM64 reader image and local downloads, 2026-12-24

These measurements use the working tree based on Kobuild `5e6001aa5761af32d4e5d2d9057a96454a835020`. They cover the six reader targets. The earlier device and Android results below still refer to their original builds.

### Local artifacts

Version `2.0.0-dev.arm2260` is a local development build. Verify the files with `shasum -a 256 -c SHA256SUMS` in the output directory before use. The three tars include the launcher and installer. The two compressed Docker exports use local tags `localhost/kobuild:bench-arm2260` and `localhost/kobuild:bench-amd2260`. Use `docker load -i FILE` to restore one.

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| kobuild-Darwin-arm64.tar | 135647232 | `9f2c117105a5808d5677fa6bf4f6cb701bce4f2cbe3af28aca9f0871b444879f` |
| kobuild-Linux-aarch64.tar | 138086400 | `089cb81937a7fd2475ad6eb352c98bd9d8995edd53ff3475b5e5625afc472601` |
| kobuild-Linux-x86_64.tar | 142049280 | `0c28c38e9ed18b81846331c86988f08060e65633bc8949dc2d1c825aea5e016a` |
| kobuild-readers-arm64.tar.gz | 274812154 | `eb134fc1f1a83778b6e20249af6942152124297376db731b6c6217dc2bcec46f` |
| kobuild-readers.tar.gz | 278962003 | `6d003bfcb7038874ae475ebd9899dfdea4a413790d9adb8cf4ffe495002d2841` |

The ARM64 Linux build used the ten pinned inputs and `.github/scripts/native-archives.sh` in Docker Desktop on Apple Silicon. The Mac build reused verified host components. The AMD64 build reused LLVM and Qt tools from Actions run `51316007697` (input tar SHA-256 `d04ee47f7eddbfbdb08cdb011f7654f36805a9ed71bbbbd89f34cd33790b38cf`) with the Qt 6 `rcc` wrappers and current reader components. For release builds, use the [native workflow](../.github/workflows/native.yml) to rebuild all three from the same revision.

All 69 local checksums passed. Both image exports passed gzip verification and loaded with the expected architecture. Test each Linux tar in an offline container without a Docker client or socket. Install Kobo first, add Kindle and PocketBook, move the installation, change `KOBUILD_HOME` and update. Both updates fetched zero component bytes. All nine Qt tool versions and six ARM link probes passed after relocation. The Mac installation also passed selective installation, relocation and a zero-byte update. Only macOS ran directly on a physical host. The AMD64 Linux tests used emulation.

### Build times on the M4 Pro Mac mini

Use a clean source export of Kobalt OSS `d8f474c3a9db2e740184ab5c8e33e58533cbb2ce`, build 2260. Use the same update configuration and generated font table (SHA-256 `f89b10e244ca102ac45fb99f8604a8c5c19f2c76e3734b7725636871987ba487`). Use eight native jobs or four container jobs and four dependency jobs. Warm the dependency cache for each SDK before timing. Use separate build roots. Run `kobuild build TARGET` for each target, then `kobuild archive kindle` and `kobuild archive pocketbook` after both ABIs are ready. Time the entire command including startup and validation.

Each cell gives seconds for one clean application build, the median of three single-object rebuilds and the median of three unchanged runs. Remove only `src/platform/CMakeFiles/kobalt_platform.dir/posix/diagnostics.cpp.o` before each rebuild. Totals include each universal archive once and use the median of the sums for warm runs. The pinned results and the earlier v2 AMD64 results are from the preceding benchmark on this Mac with the same application inputs. The pinned Kobo images ran on ARM64. The pinned Kindle and PocketBook images used AMD64 emulation.

| Target | Pinned Docker | Earlier v2 AMD64 | Updated v2 AMD64 | Updated v2 ARM64 | Native Mac |
| --- | --- | --- | --- | --- | --- |
| Kobo Qt 5 | 119.49 / 6.83 / 1.42 | 341.17 / 11.63 / 5.84 | 333.17 / 10.99 / 5.26 | 103.37 / 4.87 / 1.65 | 44.51 / 5.18 / 2.05 |
| Kobo Qt 6 | 186.05 / 8.70 / 1.48 | 545.08 / 13.26 / 5.46 | 522.82 / 12.34 / 4.74 | 181.61 / 5.62 / 1.67 | 72.91 / 5.74 / 2.08 |
| Kindle softfp | 339.37 / 6.51 / 3.01 | 500.81 / 20.65 / 15.71 | 462.53 / 8.51 / 4.06 | 157.60 / 2.89 / 1.47 | 64.33 / 2.78 / 1.75 |
| Kindle hard-float | 335.36 / 6.42 / 2.97 | 486.21 / 20.11 / 15.16 | 463.00 / 8.64 / 4.07 | 157.67 / 2.90 / 1.46 | 65.28 / 2.96 / 1.79 |
| PocketBook hard-float | 313.00 / 7.14 / 4.17 | 483.44 / 16.21 / 11.57 | 470.90 / 15.96 / 11.46 | 158.81 / 3.04 / 1.61 | 64.04 / 3.39 / 2.34 |
| PocketBook softfp | 333.76 / 7.51 / 4.30 | 483.43 / 17.49 / 12.98 | 471.03 / 17.33 / 12.91 | 157.31 / 3.05 / 1.64 | 62.95 / 3.49 / 2.45 |
| Kindle including ZIP | 679.81 / 17.85 / 10.95 | 992.58 / 46.42 / 36.14 | 931.05 / 22.52 / 13.45 | 320.14 / 10.43 / 7.53 | 134.72 / 10.64 / 8.47 |
| PocketBook including ZIP | 652.14 / 20.03 / 13.87 | 971.85 / 38.53 / 29.38 | 946.87 / 38.10 / 29.19 | 321.31 / 11.19 / 8.31 | 131.63 / 11.51 / 9.41 |
| All four ZIPs | 1637.49 / 53.27 / 27.76 | 2850.68 / 109.98 / 76.77 | 2733.92 / 83.94 / 52.65 | 926.42 / 32.11 / 19.18 | 383.77 / 33.05 / 21.99 |

All 168 timed commands passed. Each edited run recompiled the selected object. Each unchanged run compiled zero C++ objects. The clean Mac run took 23% of the pinned time and 41% of the ARM64 Docker time. ARM64 Docker was slightly quicker for warm builds. The Kobo unchanged checks still cost about 0.2 seconds more in ARM64 Docker than in the pinned images. Small differences from one machine do not predict hosted runner performance.

To isolate validation cost, run the old and new `native/check-kindle.sh` alternately three times in each container against the same softfp runtime. The median fell from 11.290 to 0.316 seconds on emulated AMD64 and from 0.198 to 0.017 seconds on ARM64. The Kindle check batches the headers, symbol versions and dynamic sections and validates every file. Kobo combines queries per binary. PocketBook still uses the application's own checks.

### Package checks and the PocketBook fix

The timings precede one packaging fix. macOS CMake installed the two PocketBook platform plugins as `0755`. Both pinned PocketBook images set `CMAKE_INSTALL_SO_NO_EXE=1`. Set this option explicitly for both PocketBook targets. Only `bin/build.sh` changed in the three SDK payloads. Updating the Mac installation fetched 10,604 bytes, then zero on repeat. Both Linux images were rebuilt and checked against their respective manifests.

Repeat both PocketBook builds and the universal archive on all three hosts. Use a fresh build directory when changing SDKs. Reusing the ARM64 Docker build tree failed because CMake still referred to the previous image's absolute compiler path. A fresh tree passed. For the AMD64 recheck, relocate the new SDK to the previous compiler path to reuse objects. Both plugins now have mode `0644` in all three ZIPs.

Compare the four ZIPs from each pair of v2 builds with `tools/compare-packages.py`, the installed `llvm-readelf` and `--arm-text` for each main reader. All 12 ZIP integrity tests passed. Each pair matched entry sets, file permissions, float ABIs, interpreters, direct dependencies, imports and exports. The two Kobo bootstraps matched. The Kindle helpers and platform plugins and the PocketBook plugins differed only in the ELF `.comment` section. The Kobo manifests and Kindle build records reflected the changed file hashes.

Repeat the [relocation check](#reader-instructions-and-data) below for all 18 reader binaries. Each relink reproduced its original `.text`. All six targets had matching function layouts and zero changed ARM, Thumb or unmapped bytes in all three pairings. Each changed word in `.text` had a matching `R_ARM_REL32` relocation and the expected address delta. The referenced bytes agreed after normalizing build timestamps and the 16-digit dependency cache keys. Changed words in `.data` and `.data.rel.ro` pointed at matching zero-terminated strings. Compare the normalized `.rodata` as a multiset of zero-delimited byte sequences. For Qt 5 first locate the three generated `qrc_notices.cpp` arrays in each binary. Decode the resource tree and decompress the files. All 51 paths and content hashes agreed. Excluding those arrays, the normalized multisets agreed for all targets. This comparison checks the observed differences. It cannot certify firmware behavior.

### Release decision

Local builds passed for Kobo Qt 5 and 6, Kindle hard-float and softfp, and PocketBook hard-float and softfp. Prefer the Mac SDK for clean builds on Apple Silicon. Use the ARM64 reader image for a Docker fallback there. The 14 installer and runtime tests, seven comparison tests and offline release simulation passed. The release simulation rejected a wrong image architecture and a mismatched ARM64 image manifest.

Before publishing, rebuild the three archives and two images on their matching runners. Repeat the pinned package and runtime checks for the release revision. This run reused earlier pinned timings and did not repeat the emulator or Android matrix. Compare a native SDK install and a matching Docker image on each Linux runner type with the same job count, dependency cache state and checkout. Measure setup and build time separately. GitHub-hosted timings, registry publication and installation from public URLs remain untested. Follow [Version 2 releases](../README.md#version-2-releases) for the corresponding source review, release gate and tag checks. Kobalt's build selection remains unchanged.

## Docker-free local builds on Apple Silicon

On 2026-12-23, use the working tree based on Kobuild `8c822bc203936ad82336563068048f7e8069288f`. The results below supersede the build 2246 findings for local use. All builds used an isolated clean Kobalt OSS checkout at `73749b0cf47f4574fb9885bb7d0d41c1fb5f40c0`, build 2258, official update configuration, the same dependency inputs and the same bundled font table (SHA-256 `f89b10e244ca102ac45fb99f8604a8c5c19f2c76e3734b7725636871987ba487`). No changes to Kobalt were needed. The M4 Pro used eight native jobs and four dependency or container jobs. Ignore build speed comparisons because host load varied.

### Final Mac SDK

Run the pinned input and host archive scripts in a fresh build directory. The input job now captures ten streams including the two test runtimes. Use the same host components and `native/release.py` to package the final launcher and runner. The retained `build/kobuild-Darwin-arm64-2258.tar` is version `2.0.0-dev.2258.4`, 135,646,720 bytes, SHA-256 `8cf8462004175592c52bb7a43fac8de3caeeaeae592678d7264ea701f8d48953`. Keep the older build 2246 archive separately.

Verify `SHA256SUMS`, install Kobo (54,438,476 component bytes), add Kindle and PocketBook (120,291,232 total), then add `kobo-tests` (15,293,612 more). Run `install --all` and `update`. The update fetched zero component bytes. The six reader kits measured 489,499 KiB with `du -Ask`, or 539,639 KiB with tests and Android scripts. This excludes the archive cache, old selections, external Android tools and QEMU. After relocation, all component checksums, nine generator versions, both Qt plugin probes and six case-sensitive ARM header and link probes passed. The softfp probes reported `0x5000200` and the four hard-float probes reported `0x5000400`. The 13 installer tests, seven comparison tests and simulated release workflow passed. No publication ran.

For the Mac adapter tests use the Debian ARM kernel with SHA-256 `1a5b58e752f586291644154ac97cfab4b9aa8236721b68c7fc675d15f746a66d`. Use the separate test output paths in [Test the Kobo adapters](../README.md#test-the-kobo-adapters). The original sequential run took about 183 seconds across both suites. Sharing the common initramfs files gave about 49 seconds with four guests and 42 with eight, excluding compilation. Both settings passed all 30 tests. Sampled memory pressure stayed normal and swap usage stayed at zero. Use four by default. On Linux, mount fixtures, source assets and test outputs at their compiled paths when crossing hosts. Qt 6 fontconfig resolved the relative font directory from the working directory. Running from the runtime directory fixed the settings and keyboard checks.

### Reproduce the comparison

Follow [Install and build](../README.md#install-and-build). Run `kobuild prepare` once. Set `KOBALT_FONT_TABLE` to the generated table, `KOBALT_BUILD_NUMBER=2258` and a separate absolute `KOBUILD_BUILD_ROOT` per method. Use Kobo diagnostics with tests off, Kindle and PocketBook Release, and Android ARM64 debug. Build each reader target and run `kobuild archive` for both universal packages. Use Kobalt's corresponding presets, package scripts and image digests from [Build inputs and package differences](#build-inputs-and-package-differences) for the controls. Both Kobo controls and Android used Linux ARM64. The Kindle and PocketBook controls and consolidated reader builds used emulated Linux AMD64. Local builds used native Darwin ARM64 tools.

The package and emulator matrix used the development kit `2.0.0-dev.2258` with the previous verified Mac toolchain and updated components. The consolidated run used the reader image below with an updated Linux SDK mounted over its kit. The Linux archive from run 51316007697 had SHA-256 `d04ee47f7eddbfbdb08cdb011f7654f36805a9ed71bbbbd89f34cd33790b38cf`. This checks the SDK in the image environment. A fresh hosted build of the final image remains separate.

| Package | Method | SHA-256 |
| --- | --- | --- |
| android | native | `7b6e483ee846ca43ccd7e3d51e1777c0d2b33f98c34b460e0726eee26206dc2d` |
| android | pinned | `b7ed9698d824cd96166adf63db8223b78ebb36b5be4f22ff3a92e9f18e5920a9` |
| kindle | native | `69ae1ceb70f5029256358f344e593f23b8f17ecf475c38e74c10c4bac2bda121` |
| kindle | pinned | `1762c78f42ec4ebfa3ac76ad5c79406dbab2dc14a72afbe6cc441e8328f4078a` |
| kindle | readers | `000010233296e25e7ea9056a747afe26f777dfaebaf1dd2896e554d672ab5b63` |
| pocketbook | native | `0f1743557ea7abc6d0664534abcc016df47aeb718cc912e51c12a3d588e1f64e` |
| pocketbook | pinned | `a80e2b4bfd990684c5ffd9c27342c138a6efceff76ee8051b6952f40cca12589` |
| pocketbook | readers | `e99ae6c024946044c49e4e597a274d28d2ea8b498b187e1c46ba77b68cd8019f` |
| qt5 | native | `c1a7466e68791a739710af1118e5bd0a632abe141602250210c052bc23e60b45` |
| qt5 | pinned | `788b53bb0818efbaea113f4210b54dd06fe2859b677aa3c9e8dfff853bf621bb` |
| qt5 | readers | `06c320074f8d3c11d70b7190fa82edb62d1ae16741f187698a6aed59e5b56847` |
| qt6 | native | `31b216006617d3eb84e79ff0030872ceff483e3a7e4812e8c8e2cb3818641829` |
| qt6 | pinned | `ee78b0529fde88c5056c274b53309dfc3417454cc54aee442353f5d7b74ebd27` |
| qt6 | readers | `89dcec7b504d6576a88945b7f461adfc9ec0e320f22abaed3fdc3ce857744c82` |

Compare each pinned ZIP to each candidate and the two candidates to one another with [compare-packages.py](../tools/compare-packages.py). Supply the matching SDKs, LLVM reader and four path probes listed below. For the last pair also pass `--arm-text MEMBER NATIVE_ELF LINUX_ELF` for each reader, using its unstripped output. All 13 comparisons had the same entry sets and permissions. Against pinned, both candidates matched 251/255 files per Kobo ZIP, 292/303 for Kindle and 299/303 for PocketBook. The differing files follow the build 2246 pattern below. The two candidates also matched each Kobo bootstrap. Neither candidate reader contained a probed host path.

The GCC and Clang builds differ in code generation and exported C++ symbols. No named C function disappeared. Clang imports the Qt 6.8 version tag instead of exporting the copy. Neither candidate added direct dependencies. Both omit the Qt 6 SDK runpath. The candidates agree on ELF architecture, float ABI, interpreter, dependencies, imports and exports. The Qt 6 generator now uses zlib on both hosts. Check the compressed resource import with the [probe](probe/CMakeLists.txt).

Repeat dependency resolution with the pinned Qt 6 system libraries and Rockchip sysroot described below. For PocketBook softfp, add the 743K3 firmware 6.10.2854 root filesystem libraries, application library links and the corresponding files from the embedded application image. Keep the symlinks intact. These checks resolved the previously missing indirect libraries and all strong imports for each package. All three universal PocketBook packages passed `kobuild-check-inkview 519`.

### Reader instructions and data

To check the address changes, take each final Ninja link command and add `-Wl,--emit-relocs` with a separate output. For Linux objects on Mac, map the container paths to the same inputs and use the native linker. Require an exact match between each relinked and original `.text` before using its relocation records. All twelve matched.

| Reader | Different bytes in data ranges | Changed 32-bit words |
| --- | ---: | ---: |
| Kobo Qt 5 | 13080 | 11346 |
| Kobo Qt 6 | 19073 | 14888 |
| Kindle hard-float | 15192 | 12226 |
| Kindle softfp | 19532 | 15045 |
| PocketBook softfp | 9630 | 8121 |
| PocketBook hard-float | 14004 | 12498 |

The two Clang builds agreed on function names, sizes, offsets and ARM mapping boundaries. No ARM or Thumb instruction changed. All changed words were `R_ARM_REL32` entries at the same offsets in `.rel.text`. Look up the symbol index in `.symtab`. Each pair named the same symbol and the word difference equaled the difference in symbol addresses modulo 2³². Compare the referenced bytes in `.rodata` using each symbol's value and size. Only 15 references per Kobo reader and 14 per other reader pointed to different bytes. Normalizing the compilation timestamps and the 16-digit libunibreak dependency cache keys made those bytes identical. These checks cover affected literals, not all read-only data or GCC output. All six Kobo builds yielded the same 51 notice payloads after decompression and sorting by SHA-256.

### Runtime evidence for build 2258

Repeat the Type Tester protocols below on fresh storage. Compare the four turns, close, restart the system and compare the reopened page and database checkpoint. All six Kobo runs reproduced the build 2246 page hash, position, 2% and firmware-specific writeback locations. All three Paperwhite 5 runs selected hard-float and reproduced the 4% result. Both Kindle ABIs passed the 26-ELF package check and userspace reading and checkpoint tests for all three packages.

The three 743K3 runs used clones of the same FAT32 volume with setup untouched. All selected softfp and reproduced the 6% position. A setup language list showed through on one native capture. A fresh run matched every pinned turn and the restored frame. The earlier overlay occurred with a different build method. Exclude contaminated frames. Returning to the stock interface remains unverified.

For Android use `kobuild prepare android` and the same Android 36 profile below. Both builds passed 27 unit tests, alignment and debug signature checks. The matching Qt kit eliminated the three extra SVG entries and Qt binary differences. Of 102 entries, 98 matched. The manifest and resource dump matched. Disassembly of `classes3.dex` differed only in input filenames. The other differences were the reader and both OpenSSL libraries. SSL code matched. Crypto and reader code differed with the host NDK builds, with matching dynamic interfaces. Both APKs contain AndroidX Work names and the same upstream QtWidgets build path. Only the pinned reader contained checkout and dependency paths. Both APKs matched across four taps and reboot. The restored RGB frame hashed to `365ecfa57966d384beb5ca49d3acef02a27057ed65e292d2383243fa9d19eb03` and the saved position was `/body[1]/DocFragment[3]/body[1]/div[1]/div[1]/h2[1]/span[1]/text()[1].0` at 0%.

### Rebuild with the retained archive

After moving the final install, repeat the seven builds in a fresh output directory with the same prepared Android target kit. All 27 package build directories across the four runs recorded clean `73749b0c` and build 2258. Both adapter suites passed on the Mac with eight guests and on the Linux QEMU user runner with four jobs. The Linux runner check used the same ARM executables inside the pinned ARM64 containers. This checks user mode without claiming a fresh Linux x86-64 host build. All 27 Android unit tests passed again.

| Final native package | SHA-256 |
| --- | --- |
| Kobo Qt 5 | `d247d3b4ead58e2ab757087032f943206be528126d010a48259462b982ff31f6` |
| Kobo Qt 6 | `5ff8e654fa3832d04115cd30cd9ab5fecf214a047206958b9c86092235ecd190` |
| Kindle universal | `000d23fa0598d2564e24411265a80c898b52f3deddaa6f50b87e915b93190d47` |
| PocketBook universal | `4f26c20768115dfbaa3171b8db76a6231d64b0ef7906cc02afdf4f1330ce1053` |
| Android debug | `774d6cf0d9fdc1f9358fa83d3c904982776ac61780d57f5cd2e1f49fd225c5a6` |

All five archives passed integrity checks. Repeat the comparisons against pinned, consolidated and the previously emulated native packages. The pinned and consolidated comparisons had the same counts as before. No ARM or Thumb instructions changed between the two native runs. The relocation check again isolated the differences to build timestamps and dependency keys. All 51 Kobo notice payloads matched. The remaining ZIP differences were installer archives, manifests and Kindle build metadata. The complete system runs used the earlier packages in the matrix above. The final rebuild received static comparisons and application tests only.

Between the two native APKs, only the reader library changed. Decode the AArch64 `ADRP` and `ADD` immediates against the program counter and compare the strings at the resulting addresses. All 51 changed page calculations fed changed additions. Of 13,627 changed additions, 13,626 referred to the same strings shifted by 21 bytes. One referred to the moved compilation timestamp. After removing that timestamp and its terminator from each `.rodata`, the remaining differences were 238 big-endian timestamp fields and 146 relative offsets shifted by 21 bytes. This explains the two Mac builds. It does not prove equal instructions across different NDK host compilers.

### Local adoption and remaining coverage

Use the standalone launcher for local development. Keep Kobalt's existing Docker commands available. In a separate Kobalt change, add explicit native and Docker choices, check the selected family and SDK version before starting, print the mode and stop on failure. Keep the existing pinned CI jobs until the fresh host and package checks pass there. Do not silently retry a failed build with another compiler. Kobalt `develop` advanced to `d8f474c3` during validation. These comparisons cover the fixed build 2258 revision only.

| Target | Evidence and limits |
| --- | --- |
| Kobo Qt 5 | Reading, writeback and restart agree under the substitute loader. The SDK glibc 2.19 loader also crashed before a C probe printed its first line in a full ARM guest, before loading any reader. This cannot establish stock loader compatibility. |
| Kobo Qt 6 | Adapter tests, loading, writeback and restored pages agree. The compressed resource import now agrees between the candidates. |
| Kindle hard-float | Both the package tests and full Paperwhite 5 system matched. |
| Kindle softfp | Package and userspace tests matched. The older system profile still needs firmware preparation with `kindletool`. |
| PocketBook softfp | The static audit and clean 743K3 reading checks passed. Setup overlays and stock interface return limit coverage. |
| PocketBook hard-float | Dependency and InkView checks passed. No Rockchip system profile was available for selection and restart. |
| Android ARM64 | The debug APKs agree on packaged Qt, Java behavior tested, resources and reading. This does not cover every native library path or release signing. |

The tests support local development. They do not establish full firmware equivalence or authorize a production switch. No physical devices, hosted publication or Git integration were used.

## Apple Silicon component validation

On 2026-12-23 the Apple M4 Pro (24 GB, Darwin arm64) used eight native jobs, four container jobs and four dependency jobs. Kobuild `8c822bc` differs from `c093e3f` only in native Markdown files. The SDK used version `2.0.0-ci.c093e3f95050e2336f74f2115325295134d62330` and the eight verified inputs from [run 51316007697](https://github.com/nicoverbruggen/kobuild/actions/runs/51316007697). The reader image export from that run is a raw gzip stream with SHA-256 `864c29fa4939f858cc6830d25170c59343fe9c69b82f8b3cf27a9b8b8e99deee`. Use the artifact API directly if the CLI tries to unpack it as a ZIP.

The [Mac archive recipe](../.github/scripts/native-archives.sh) ran from fresh build directories with cached source downloads. Peak process RSS was 1,233,715,200 bytes. All ten installer tests passed. The local `build/kobuild-Darwin-arm64.tar` is 119,013,376 bytes with SHA-256 `981069f006db7e8df7f8edc85263ef8737bfc048e79478dfd7e87b26d637c19b`.

A second installation fetched 53,103,324 component bytes for Kobo, 40,650,732 more for Kindle and 25,200,608 more for PocketBook. Adding Android scripts and repeating the update each fetched zero bytes. The active installation measured 487,150 KiB with `du -Ask`, excluding the download cache, prior selections and external Android tools. After moving the installation, all component checksums, Qt 5 compiler probes and all nine generator version checks passed. All six C++ link probes used both `xt_DSCP.h` and `xt_dscp.h`. The ELF flags were `0x5000200` for Kindle softfp and PocketBook softfp and `0x5000400` for the other four targets.

### Kobalt packages on Apple Silicon

Use Kobalt OSS `cd8f642c5ce034a85173a9f435ca4308d5ee019e`, build 2246, and font table SHA-256 `30a024c0997b1cfc798eca8728199537fc136e6a7cbfcc47388e34c4c9b33642`. The [handoff](HANDOFF.md) describes the build commands. Use the same prepared dependency archives, official configuration, Kobo diagnostics with tests off, Release for Kindle and PocketBook and debug for Android. The pinned references used the digests from `cmake/sdk-image.sh` at that commit and the corresponding CMake presets in separate output directories. Both universal packages used the same Kobalt archive scripts. The consolidated image ID was `sha256:c2aad9c32cde94b5b53e4e4c6fbea289eef8372510aa3c10f5a7f437656af004`. Docker ran the pinned Kobo and Android images on Linux ARM64. Both pinned Kindle and PocketBook variants and the entire consolidated image ran under Linux AMD64 emulation.

The shared checkout advanced during the first pinned PocketBook build. One object expected `vertPageRight(lvRect const&, int)` and the other defined the newer page-reference overload. I discarded both affected PocketBook runs. A clean local copy of the original commit fixed the link. All final build headers report the same clean revision and number. All targets passed a clean application build, a rebuild after touching the generated resource or build information header, and an unchanged build. Machine load varied and only the pinned builds reused compiled dependencies. These results exclude timing comparisons.

Peak memory in MiB for the initial application builds follows. Native values measure maximum process RSS. Docker values measure the entire container cgroup. The two scopes differ.

| Target | Native | Pinned | Consolidated |
| --- | ---: | ---: | ---: |
| Kobo Qt 5 | 532 | 2124 | 1398 |
| Kobo Qt 6 | 629 | 3104 | 1479 |
| Kindle hard-float | 517 | 2771 | 1643 |
| Kindle softfp | 515 | 2771 | 1582 |
| PocketBook softfp | 518 | 2736 | 1425 |
| PocketBook hard-float | 511 | 2826 | 1412 |
| Android | 2229 | 5286 | Separate SDK |

All 14 archives passed ZIP integrity checks. SHA-256 values identify the final packages.

| Package | Build | SHA-256 |
| --- | --- | --- |
| Kindle | Native | `be9d2f6fb3604375b1140bb0a8ac5e2b3d5ab40c9f87de1de8b632a80df98fc7` |
| PocketBook | Native | `bf94e52622617e3388b2bc9385cd9a1b0303fe978cb857f6307b86502e45a5bb` |
| Kobo Qt 5 | Native | `3b490be6ae295ba40a23eaa3e08d1f4fbcbf798a20571b57f31c6affca80b260` |
| Kobo Qt 6 | Native | `37f2efaf203c9495285234f30c7024738438b9b7ff2fb67f2644a4a6a52a3f34` |
| Kindle | Pinned | `2bcf347660675113002d6601c1f22efd9303d942fed9d83aed8e876bb0acf5b2` |
| PocketBook | Pinned | `31f38ee75a541ef3b4fc31e59ab5f56d90a97d91db01226c61801d240dbcaadd` |
| Kobo Qt 5 | Pinned | `888e783b597285aa36580199034c05fe2a7ed2e08135997e245e09e217f6059b` |
| Kobo Qt 6 | Pinned | `2a826ffd63ceeef2eb64bbde60606268594084442b167e993d27ee94d9d32da4` |
| Kindle | Consolidated | `1bbee8f478ed49f66d2a00adda8696c910ee35d53066458da5557a726e90668b` |
| PocketBook | Consolidated | `89f94685e3c8aba520d7f8e74b66f06972b28740da2827e783af139d613927c2` |
| Kobo Qt 5 | Consolidated | `802648624912ad1802eb8d4257cc2e79e035948138ed73bad620666da6dea6ec` |
| Kobo Qt 6 | Consolidated | `f07493c0fee0753af89ce37c993bf9b8448aa2d33522e83088898f46d182f6d6` |
| Android | Native | `a14272f9ddef83d4c4453fe809ca961b56f88c5d045c05e24a21daa62bc7fabc` |
| Android | Pinned | `0c3bd57971233488905ec0fb966efd8e215679ef140af500369eb932696cf71f` |

[Package comparison](../tools/compare-packages.py) with the relocated LLVM reader found no missing or extra reader ZIP entries. Each candidate matched 250 of 254 entries against each pinned Kobo build, 291 of 302 for Kindle and 298 of 302 for PocketBook. The two candidates matched 251, 251, 291 and 298 entries respectively. The Kobo bootstrap binaries matched each other. Both candidates omitted the reference readers' build paths.

### Kobo runtime checks

All three packages passed on each emulated Clara BW with 4.46.23852 and 6.1.286258. Use fresh storage for each ZIP, a fixed 09:00 display clock and Trevelyan’s Type Tester KEPUB. Wait for library import and hook initialization. Open the cover and confirm Kobalt logs `reader: reading`. Turn four pages, wait for the prologue and completed pagination, close to My Books and stop the system. Start again with the same storage and reopen the book.

All twelve 1072 × 1448 frames before closing and after restarting had planar BGR SHA-256 `88ceba1e7172485766549e4547c3d2daeb47758fd72dfe524752aa9b4a28cea6`. Every saved position was `/body[1]/DocFragment[3]/body[1]/div[1]/div[1]/p[2]/span[1]/text()[1].167` at 2%. Native writeback was verified at `OEBPS/prologue.xhtml#kobo.5.1` on firmware 4 and the same location with `:167` on firmware 6. Firmware 4 uses a substitute loader in this emulator. This result leaves the old glibc 2.19 loader issue open.

### Build inputs and package differences

The Mac and Linux reader kits use Clang 20.1.8 and Qt generators 5.2.1, 6.5.2 and 6.8.3. The pinned compilers were GCC 11.4.0 for Kobo, GCC 14.4.0 for Kindle and PocketBook softfp, and GCC 15.2.0 for PocketBook hard-float. Docker reported 1,689,416,636 bytes for the consolidated image. The following SHA-256 digests select the pinned `ghcr.io/nicoverbruggen/kobuild` images.

| Target | Digest |
| --- | --- |
| qt5 | `27861f48f6fb92e106f2cd0d5b99a1a9d893b9bb95f391fc8940bbb7f6b55317` |
| qt6 | `0e9ff2d3afe09f963031204e53184bcafeeac5e0a47deb157b192db1438d557c` |
| android | `d42aac6284da20c197d8ebcd9e17629e6e47842e5d00279523e3abb91cc95d5e` |
| kindle | `58a7e2d54140e69d58a114d1324fe3a26a74ca57d6f85220a09316bb1d83ac28` |
| kindle-softfp | `85ede67cbf031cce4d4136686e6cc58da0f18cf1574398a81508fd6097fde3f7` |
| pocketbook-armhf | `6481a4586bda5e09cef200998d2b6729124b7c3b3617e29471c42392ebee109a` |
| pocketbook | `ded85e48137d016c1ef0b4eb1249c4ff4abada5ede51af62ba31e1f9e511fa2a` |

For each of the six relocated SDKs, compare the eight pairs of Linux headers whose names differ only in case against the input archives. All 96 files matched byte for byte at their preserved paths. Preprocessing each include with `-E -P -x c++` matched preprocessing the original on standard input after trimming outer whitespace.

All five comparison tool tests passed. Run the package comparison with `--readelf` pointing to the relocated `host/bin/llvm-readelf`, the respective hard-float and softfp SDKs for universal packages, and path probes for `/Users/`, `/work/`, `/dependency-cache/` and `/opt/kobuild/`. Compare pinned to native, pinned to consolidated and native to consolidated for each reader ZIP. Compare Android separately.

Reader permissions, links, installer ownership, assets, launchers and release metadata agreed. The Kobo differences against pinned were the bootstrap, its installer tarball, reader and checksum manifest. Each Kindle ABI changed the reader, device information helper, power bridge, repaint helper and platform plugin. The build JSON also changed. PocketBook changed both readers and platform plugins. The candidate helper and plugin code and read-only data sections matched each other.

The pinned and Clang builds differ in code generation and C++ symbols. The ARM interpreters and float conventions agreed. No named C entry point disappeared and no direct library dependency was added. Some binaries dropped unused math, thread, dynamic loader or Qt Widgets dependencies. Kindle and PocketBook import the versioned Qt tag where GCC used a copy relocation. Both Qt 6 candidates dropped the SDK runpath `/tc/arm-kobo-linux-gnueabihf/qt6/lib`. The two candidates use different Qt 6 resource imports, `qt_resourceFeatureZlib@Qt_6` on Mac and `qt_resourceFeatureZstd@Qt_6` on Linux. Decompressing the generated notice resources gave the same 51 payloads including duplicates across all six Kobo builds. Their order can differ.

For each candidate reader, verify the packaged `.text` against its unstripped ELF. Compare function names, offsets, sizes and ARM mapping symbols. All six pairs had identical function layouts and `$a`, `$t` and `$d` boundaries. In table order below, 16,813, 52,987, 15,575, 14,310, 16,115 and 13,481 bytes differed in `.text`. Every difference fell inside a `$d` data range. No ARM or Thumb instruction byte differed between the two candidates. This check excludes the GCC reference. Read-only data layout, build dates and libunibreak cache keys differed. The check does not prove that every literal refers to equivalent data.

The symbol checks found no unresolved strong imports. Ten indirect Qt 6 dependencies resolved with the image's `/usr/lib/arm-linux-gnueabihf`. Eleven indirect Rockchip dependencies resolved with the pinned sysroot's `usr/lib` and `usr/local/lib` under `/opt/pocketbook-rk/arm-buildroot-linux-gnueabihf/sysroot`. All three PocketBook packages passed `kobuild-check-inkview 519` for both readers and plugins. The softfp SDK check still lacks `libcrypto.so.1.0.0`, `libcurl.so.4`, `libfreetype.so.6`, `libhwconfig.so`, `libicui18n.so.58`, `libicuio.so.58`, `libicuuc.so.58`, `libjpeg.so.8`, `libpng12.so.0`, `libssl.so.1.0.0` and `libtiff.so.5` through InkView in all three builds. This static check remains inconclusive.

### Kindle and PocketBook runtime checks

Use Type Tester with SHA-256 `1050bc7af6a6b19267319c8b56965ca7cbf63abedfa8079ab5c4eacbb6c407ac` for all systems. Keep the KEPUB extension on Kobo and use `TypeTester.epub` elsewhere. Start each run with fresh application data. Compare the four turns against pinned. Check the selected executable through `/proc`, close, sync storage and restart the entire guest. Reopen, capture the restored page and check the SQLite text position. The hashes below use 8-bit RGB.

On Paperwhite 5 firmware 5.19.2, use `--no-opkg`, remount user storage with execution enabled and run `sh /mnt/us/kobalt/launcher/launch.sh --book /mnt/us/documents/TypeTester.epub`. All three ZIPs selected `kobalt/runtime/kindle-armhf/bin/kobalt`. Close through Library and Exit Kobalt. All four turns agreed outside the top 68 rows containing the clock. The fourth and restored frames measured 1236 × 1580 after cropping and hashed to `145501da2d535ad006718198d64411202e628b0219f9198bcb6c972d8b364c0d`. All three saved `/body[1]/DocFragment[4]/body[1]/div[1]/div[1]/h2[1]/span[1]/text()[1].0` at 4%.

All six runs of `cmake/kindle/verify-package.sh --inside` used the packaged ZIP, checksummed 5.19.2 or 5.16.2.1.1 libraries, offscreen plugins and QEMU user mode. Each audited 26 ELFs including interpreter, dependencies, float ABI and the GLIBC 2.20 ceiling. The power bridge, library, book opening, changed page pixels, checkpoint and restored pixels passed on both ABIs. Only the hard-float system profile was available. Preparing another firmware requires the missing `kindletool`.

On InkPad Color 3 (743K3) firmware 6.10.2854, transfer the extracted ZIP contents to fresh FAT32 storage. From the serial console as `sreader`, run `sh /mnt/ext1/applications/kobalt.app /mnt/ext1/TypeTester.epub`. All three selected the softfp `applications/kobalt/bin/kobalt`. Back saves and backgrounds the book. Sync and terminate the process with SIGTERM after the checkpoint. Exclude the top 80 rows. All four turns agreed in the clean comparisons. The fourth and restored frames measured 1404 × 1792 and hashed to `a7203f7aaf637502a517b1df3ea79d351d45f5209bb332e2076dcdb42f969f43`. All saved the Kindle text position at 6%.

Resetting only the PocketBook application retained progress, so I discarded that run. Setup text remained visible in one consolidated capture. Fresh candidate runs matched pinned. The pinned run selected English and skipped Wi-Fi. The candidate runs left setup untouched. No run accepted the firmware terms. Return to the stock interface remains unverified. The available system models use Allwinner or i.MX. There was no Rockchip profile to exercise hard-float selection.

### Android debug builds

Both builds used Qt 6.11.3 and NDK 27.2.12479018. CMake reported Clang 18.0.3 on Mac and 18.0.0 in Docker. Both passed Java checks, 27 unit tests, `zipalign -c -P 16 4` and v2 debug signature verification.

The APKs shared 93 identical entries. The Mac SDK includes Qt SVG and the image lacks it. Native packaging added Qt6Svg, the SVG image plugin and the SVG icon plugin. The manifest matched. The resource table added the Qt6Svg load item. Disassembly of `classes3.dex` matched after excluding file names. Synthetic lambda metadata differed. The other seven changed entries were QtCore, QtGui, QtWidgets, the SQLite plugin, OpenSSL's two libraries and the reader. QtCore, QtGui and QtWidgets matched their respective SDK files. Build IDs differed. Widgets and SSL had identical `.text`, while the other five had different code. The different SDK binaries and SVG behavior still need compatibility evidence. The DEX path hits included the AndroidX Work namespace. Both prebuilt QtWidgets files contained `/Users/qt/work/`. Only the pinned reader contained `/work/` and `/dependency-cache/` source paths.

Install each APK separately on a headless Android 36 default ARM64 emulator at 720 × 1280 and density 300. Open the EPUB through a media content URI with ACTION_VIEW. Turn four pages, close with Back, force-stop and read SQLite. Reboot with ADB, reopen from the library and close again. Both saved `/body[1]/DocFragment[3]/body[1]/div[1]/div[1]/p[1]/span[4]/text()[1].128` at 1%. All four pre-reboot and restored RGB frames hashed to `8f0697de57e77d6357019f53196545a60f15c703482c2a4806719f3be551106c`.

### Kobo adapter tests and verdict

Configure separate tests with `KOBALT_BUILD_TESTS=ON`, `KOBALT_QEMU=/usr/bin/qemu-arm` and build `kobo-tests`. Both 2.0 kits failed default configuration at `cmake/targets/kobo.cmake:230` because they lack the imported SQLite driver target. For tests only, use `CMAKE_PROJECT_INCLUDE` to declare the missing `Qt5::QSQLiteDriverPlugin` or `Qt6::QSQLiteDriverPlugin` as an imported module with its location set to the pinned plugin. Use the pinned CTest commands for each Qt version with the executable and module paths redirected to each build. This runs the same QEMU, Linux loader, Qt libraries, SQLite and offscreen plugins in the pinned container.

Initially both Mac builds failed `pewter.library-tab` and `model.custom-pins`. The binaries embedded absolute Mac paths to the staged assets and cat SVG. Mount the build's `assets` and source `tests/fixtures` at those same absolute paths read-only. Without recompilation the Mac tests then passed. Each method passed 16 of 16 Qt 5 and 14 of 14 Qt 6 checks. The unmodified SDK test configuration remains a gap.

| Target | Result for both candidates against pinned |
| --- | --- |
| Kobo Qt 5 | Reading and restart matched. Firmware 4 loader coverage and default test configuration remain open. |
| Kobo Qt 6 | Reading and restart matched. The compressed notice contents matched. Default test configuration remains open. |
| Kindle hard-float | Launcher selection, userspace checks, reading and restart matched on Paperwhite 5. |
| Kindle softfp | Userspace checks matched. Full system selection and restart remain untested. |
| PocketBook softfp | Reading and restart matched after clean setup. Indirect library audit, setup artifacts and stock interface return remain open. |
| PocketBook hard-float | Static checks passed with the full SDK. Runtime selection, reading and restart need a Rockchip profile. |
| Android ARM64 | Native and pinned debug reading and restart matched. SDK library differences, extra SVG support and embedded paths remain open. |

**Hold integration.** The tested reading workflows agree. These results do not establish full package equivalence. Resolve the open runtime and SDK differences above and verify the remaining reader data differences before accepting all targets. This comparison covers build 2246 only. The shared Kobalt branch moved during validation.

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
