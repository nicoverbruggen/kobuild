# SER5 handoff

## Goal for the SER5

Copy this block into a new session in the Project E-Ink workspace on the SER5.

```text
/goal Implement kobuild 2.0 on the SER5. Deliver downloadable native SDKs and slim Docker images built from the same pinned components. Work in repos/tools/kobuild on codex/native-device-sdks. Read the applicable workspace and repository instructions, then native/PLAN.md, native/HANDOFF.md and native/PROGRESS.md. Follow the 2.0 plan if the original Qt 5 plan differs.

Start on native Linux AMD64. Follow the workspace build limits and keep heavy jobs sequential. Prove the existing Kobo Qt 5 compiler, linker and Qt generators work after relocation. Build and package Kobalt with Docker unavailable. Repeat for Kobo Qt 6, Kindle armhf and softfp, PocketBook softfp and armhf, and Android ARM64. Keep Android optional. Record this baseline before changing the SDK layout.

Continue through the plan. Separate host tools from target files, share the compiler and Qt generators, and generate reproducible archives with a versioned checksum manifest. Implement selective installs and updates. Test fresh, relocated and offline builds, corrupt downloads and interrupted updates. Prepare slim Linux AMD64 and ARM64 images from the same components. Test distribution locally without publishing. Preserve macOS ARM64 support, the existing Docker workflows, pinned images and CI. Keep Kobalt launcher integration separate and obtain approval before changing Kobalt.

For each target, compare both new build modes directly with the pinned pre-2.0 image using identical application inputs. Compare extracted payloads by SHA-256. Where bytes differ, apply every relevant compatibility check in native/PLAN.md. Explain differences and resolve any that may affect loading, linking or behavior. Test both universal ZIPs and the Android debug APK. Physical device testing is unnecessary. Never count emulation as native host verification.

Measure clean, edited and unchanged build times, peak memory, download sizes and installed sizes. Aim for 125 MiB compressed and 500 MiB installed for all six e-reader SDKs with one host toolset, and 300 MiB compressed per complete e-reader Docker image. Report extra prerequisites and caches separately. Prioritize correctness and reproducibility. Reuse valid caches and avoid diminishing returns.

Work autonomously through all attainable checks. There is no time limit or fixed token limit. Track the original allowance of 30 percentage points of weekly quota across sessions. Do not restart the allowance. If usage or the original baseline is unavailable, tell me before expensive investigation. Finish independent work before reporting blockers. Update native/PROGRESS.md with evidence for each target, remaining host checks and redistribution issues. Leave changes unstaged and uncommitted. Do not push, publish or install on devices. Finish with a concise report of verified results and outstanding work.
```

## Handoff transcript

**Where should I resume?**

Use the `codex/native-device-sdks` branch of kobuild on the SER5. Read the local workspace instructions, the [kobuild 2.0 plan](PLAN.md) and the [Mac results](PROGRESS.md). The first milestone is native Linux AMD64 validation. The workspace plan `plans/kobuild-nickel-qt5-macos.md` contains the original Qt 5 checks. Its implementation hold was lifted.

Cover both Kobo versions, both Kindle ABIs, both PocketBook ABIs and Android ARM64. Keep application sources, CI and existing SDK images unchanged during validation. Record the Linux results alongside the Mac measurements before separating the shared compiler from Kobo Qt 5. No release or device installation is authorized by this handoff.

**What is the first test?**

Confirm `uname -sm` reports `Linux x86_64` on the physical machine. Follow the local build limits and keep heavy jobs sequential. Start with [standalone Qt 5](../README.md#experimental-standalone-qt-5-sdk) and the same Kobalt revision as the Mac run if available. Use a fresh Linux work directory. Check each preparation log and avoid copying Mac tools or compiled dependencies.

Prepare the matching Kobalt font table and dependency downloads before testing offline. Move the SDK to a second path. With Docker unavailable, run these commands from the indicated directories. Use your workspace build launcher for each build or check.

```sh
# In kobuild, set SDK to the moved directory.
(cd "$SDK" && sha256sum -c SHA256SUMS)
bash nickel-qt5/native/check.sh "$SDK" build/relocated-qt5-check

# In Kobalt OSS, with SDK still exported.
bash "$SDK/bin/kobalt.sh" "$SDK" build/kobo-qt5-native
bash "$SDK/bin/kobalt.sh" "$SDK" build/kobo-qt5-native
```

**Which pitfalls should I avoid?**

Kobalt's Qt 5 preset loses the override in nested compiler checks. The launcher passes the toolchain directly. Keep each target's private headers, compiler support libraries and float ABI together. Match the Qt generators to the target release. The old glibc loader crashed under QEMU even on the container baseline. Keep the existing Linux adapter tests separate from firmware validation.

**What comes after Qt 5?**

Follow the [other device recipes](../README.md#native-kobo-qt-6-kindle-and-pocketbook-builds). Check the Linux QtCore SONAME, generator dependencies, relocation and both universal archives. Android needs Linux paths for the Qt host and JDK. Verify the debug APK, ARM64 contents and Gradle tests. Compare clean, edited and unchanged builds with the pinned containers on the same machine. Record job counts, peak memory, compressed and installed sizes, tool versions, package metadata and ABI differences. Use the same source revision and build settings on both sides.

**What counts as a pass?**

Follow the [2.0 acceptance criteria](PLAN.md#acceptance-criteria). Compare each result with the pinned pre-2.0 build. Record identical payloads by hash. For changed payloads, document the evidence for compatibility and any unresolved differences. Include both ABIs for Kindle and PocketBook even though the Mac timings sampled only one container per family. Physical device testing is optional under the 2.0 plan. This supersedes the device requirement in the original Qt 5 plan.
