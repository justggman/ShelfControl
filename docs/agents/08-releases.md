<!-- Part of "Working on this add-on". Index: ../../AGENTS.md -->
## Releases

The first `## x.y.z` heading of `CHANGELOG.md` is the version. A tag `v*` builds the package with the
BigWigsMods packager and uploads it to CurseForge (`.github\workflows\release.yml`, `.pkgmeta`). The
package holds only what players need: `tests`, `tools`, `docs`, `AGENTS.md` and the Russian README are
left out. Tagging is the maintainer's step.

`tools\release.ps1` is the release in one run, once the maintainer said yes to the version and the top
`## X.Y.Z` of `CHANGELOG.md` is committed on `main`: it checks first (game closed, clean `main` not behind
`origin`, no tag `vX.Y.Z` here or on `origin`), runs `tools\deploy.ps1`, makes the annotated tag, pushes
`main` and then the tag, and waits up to `-WaitSeconds` (90) for the Release run. The last line is
`RESULT <word>: ...` with an exit code (the list is at the top of the script); `actions-not-started` or
`actions-running` means the tag is on GitHub and the run will do the rest when Actions works again.
`-DryRun` only checks and builds a test package; `-Status` tells where the release of a version stands.

`-ManualUpload` is only for when the maintainer wants the release now while Actions is down, and only on
their word: it builds the package from the tag as the packager does (`tools\release_pack.py`, byte for byte
the packager's files), puts it into the GitHub release, uploads it to CurseForge (user variable
`CF_API_KEY`, never printed) and writes the CurseForge file id into the release notes. The workflow skips
a tag whose release already holds the package, so a run that starts later adds no second file.
