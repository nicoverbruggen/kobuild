# kobuild 2.0

Build each SDK once per supported platform. Offer it as a download for local builds and as part of a Docker image. Both paths use the same pinned target files, compiler settings and package checks. Keep the existing images and CI working throughout the transition.

The [Linux comparison](PROGRESS.md#linux-amd64-validation) covers all six reader targets and Android on a Ryzen 7 5800X3D. The [Mac prototype](PROGRESS.md#apple-silicon-prototype) predates the component archives. See the [installation instructions](../README.md#install-and-build) for working commands and [hosted checks](PROGRESS.md#hosted-ci-and-release-checks) for the current CI results.

## How developers use it

Install one device family with `kobuild install kobo`, `kobuild install kindle` or `kobuild install pocketbook`. Offer Android separately with `kobuild install android`. Use `kobuild install --all` for every family, including Android. Reuse verified components across installations and download only changed components on update.

Kobalt integration remains separate. Keep the existing Kobalt build commands. In a future Kobalt change, let the launcher select a compatible local SDK when installed and use the pinned Docker image otherwise. Print the selected version and build mode. Support explicit choices such as `./build.sh kobo --native` and `./build.sh kobo --docker`. An explicit choice must succeed in that mode or explain what is missing. Never retry a failed compilation in a different mode.

## What goes into a release

| Component | Contents |
| --- | --- |
| Host tools | Native ARM cross-compiler, linker, binary tools and packaging tools for macOS ARM64 or Linux AMD64 |
| Qt generators | Host builds of `moc`, `rcc` and `uic` matching Qt 5.2.1, 6.5.2 or 6.8.3 |
| Kobo | Separate Qt 5 and Qt 6 target headers, libraries, startup files and toolchains |
| Kindle and PocketBook | Separate softfp and armhf targets for each family, with matching runtimes and universal ZIP packaging |
| Android | Optional ARM64 build support that reuses compatible Qt, JDK, SDK and NDK installations |

Use GitHub Releases for versioned native archives, checksums, notices and matching source bundles. A fresh host with the documented prerequisites must be able to install and build without Docker, a VM, emulation or a kobuild checkout. Include a way to prepare the font table and dependency downloads before offline builds.

Use a versioned manifest to map each host and target to its required components, revisions, sizes and SHA-256 digests. Share identical files across targets. Include the host, ABI and component identities in compiled dependency cache keys. Verify downloads before installation and preserve the last working version if an update fails.

The [version 2 workflow](../README.md#version-2-releases) builds one Linux AMD64 reader image from the tested Linux tar. Linux ARM64 remains a separate goal. Build that image from the same target archives and matching Linux ARM64 host tools. Keep platform coverage explicit. Verify each supported combination on its own architecture before advertising it. Preserve the existing Docker entry points, pinned 0.x images and Linux desktop workflow.

## Size targets

| Scope | Target |
| --- | ---: |
| All six e-reader targets and one set of host tools, compressed | 125 MiB |
| Same SDKs installed, counting shared files once | 500 MiB |
| Complete e-reader Docker image, compressed, per Linux architecture | 300 MiB |

Report the full cost of a fresh installation alongside these targets. Count additional host prerequisites, Android, source downloads and caches separately. Measure the actual downloads for one family, all families and an incremental update. Splitting a single archive can increase the total download. Treat the size targets as engineering goals and retain required runtime files and notices.

## Acceptance criteria

Use the pinned pre-2.0 kobuild image for each target as the reference. Build the same application revision with the same dependencies, build number, flags, font data and configuration. Record the reference image digest, host, target ABI and tool versions. Compare each 2.0 native and Docker output directly with that reference. A match between two new builds alone is insufficient.

Compare the delivered binaries, libraries and package contents after extraction. Record SHA-256 hashes. Identical payloads pass the binary comparison. If bytes differ, explain the differences and demonstrate compatibility for each affected target.

- Check the ELF architecture, instruction set, float calling convention, interpreter, runtime search paths and shared dependencies. Verify that the target runtime provides all imported symbols and required versions, including glibc, GLIBCXX and CXXABI where applicable. Compare required exports and the ABI at each plugin or library boundary.
- Check package paths, permissions, ownership, links, metadata and assets. Account for differences such as timestamps, build IDs and signatures separately. Reject leaked host paths, host binaries and missing runtime files.
- For Kobo, compare the bootstrap and reader, hook entry points and Qt dependencies. For Kindle and PocketBook, check both readers, the runtime selection logic and each bundled library in the universal ZIP. For Android, compare the manifest, Java bytecode, resources and ARM64 libraries. Verify APK alignment and signing against the intended build configuration.
- Run the existing SDK, package and application checks against both builds where applicable. Investigate regressions and use targeted loader or integration tests when static checks cannot explain a change. A failure shared by both builds is inconclusive for that check. Record the limitation and obtain other evidence before relying on it.

Require identical or demonstrably compatible results for every supported combination. Unexplained changes that could affect loading, linking or behavior block acceptance. Physical device testing is optional. This comparison establishes compatibility with the reference build and makes no independent claim about firmware behavior.

## Implementation order

1. Validate the existing recipes on native Linux AMD64. Compare native and Docker builds at the same Kobalt revision. Record clean, edited and unchanged timings, memory, sizes and package differences.
2. Move the shared compiler out of the Kobo Qt 5 installation. Install Kindle or PocketBook alone and verify that neither pulls in the Kobo SDK. Share the Qt 6.8.3 generators.
3. Generate reproducible archives and the manifest. Compare independent builds, relocate the installation, check links and digests, then build each package with the preparation trees and Docker unavailable.
4. Assemble and test the slim Docker images. Apply the [acceptance criteria](#acceptance-criteria) to every native and Docker build.
5. Implement selective installation and updates. Test a clean install, a repeat install, a single changed target, a corrupt download and an interrupted update.
6. Integrate SDK selection in Kobalt separately. Exercise automatic selection, both explicit modes and existing CI from a standalone Kobalt checkout.
7. Review the comparison results for each target. Resolve compatibility gaps and check [third-party notices](../NOTICE), redistribution permissions and matching source availability, including NickelTC provenance, before publishing any SDK or image.
