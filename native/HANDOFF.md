# SER5 handoff

Edited handoff transcript for the next build session.

**Where should I resume?**

Use the `codex/native-device-sdks` branch of kobuild on the SER5. Read the local workspace instructions, the workspace plan `plans/kobuild-nickel-qt5-macos.md` and the [Mac results](PROGRESS.md). The implementation hold in the original Qt 5 plan was lifted. The experiment now includes both Kobo versions, both Kindle ABIs, both PocketBook ABIs and Android ARM64. Keep application sources, CI and existing SDK images unchanged. No release or device installation is authorized by this handoff.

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

Follow the [other device recipes](../README.md#native-kobo-qt-6-kindle-and-pocketbook-builds). Check the Linux QtCore SONAME, generator dependencies, relocation and both universal archives. Android needs Linux paths for the Qt host and JDK. Verify the debug APK, ARM64 contents and Gradle tests. Compare clean, edited and unchanged builds with the pinned containers on the same machine. Record job counts, peak memory, compressed and installed sizes, tool versions, package metadata and ABI differences. Use the same source revision and build settings on both sides. Keep device results open until the relevant hardware is tested.

**What decisions remain?**

Which physical readers are available for runtime checks? For Kobo firmware 4.x, confirm the model and firmware before testing Nickel startup, plugin loading, opening a book, turning pages and returning to Nickel. Use the `diagnose` skill for a reproducible failure and `handoff` if another session needs to continue.
