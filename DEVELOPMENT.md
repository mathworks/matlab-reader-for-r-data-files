# Development

This repository is scoped as a MATLAB&reg; reader for common analytical R&reg;
data files. Keep changes aligned with the support matrix in `README.md`.

## Feature review workflow

Create `develop` from `main`. Start each feature on `feature/<feature-name>`
from `develop` and submit a pull request targeting `develop`. Review and merge
one feature at a time. When the selected features are ready for release,
review `develop` into `main` before tagging.

For this repository, CI runs on Linux with MATLAB R2023b and R2026b.
R2023a remains the runtime minimum; R2023a validation is performed manually.
Windows is not included in CI. These CI choices do not narrow runtime platform
support. Do not add compatibility workarounds to the development build plan.

## Development Setup

Use MATLAB R2026b for the TOML project and release build. Runtime importing
supports R2023a and later. From the repository root:

```matlab
openProject("matlab.toml")
```

R is not required at runtime. `Rscript` is only needed to regenerate synthetic
fixtures or run live R oracle validation. The generated fixtures under
`tests/testdata/synthetic` are ignored by Git.

The optional real-world validation corpus is downloaded on demand:

```matlab
rdata.test.downloadValidationCorpus()
```

The download helper writes to `tests/testdata/corpus`, verifies byte counts and
SHA-256 hashes, and creates the manifest used by `realWorldCorpusTest`.

Regenerate synthetic fixtures when R fixture definitions change:

```matlab
openProject('matlab.toml')
rdata.test.generateSyntheticFixtures(string(pwd), Force=true);
```

This command works on Windows&reg; and Linux&reg; when `Rscript` is on `PATH`. Set
`RDATA_RSCRIPT` to the full executable path when it is not.

## Validate and package

Run tests from the R2026b TOML project through the build plan:

```matlab
buildtool check test
buildtool testall
```

The default suite excludes Slow-tagged tests; testall includes them. Keep
detailed results and coverage records separate from public documentation.
R2023a package/runtime checks are manual and do not use CI compatibility shims.

For a release build in R2026b:

```matlab
openProject("matlab.toml")
setenv("RDATAREADER_VERSION", "v0.1.0")
buildtool archive
```

Before building, install the static-help dependency with
`python -m pip install -r tools/requirements-build.txt`. The build runs the full
test suite and static analysis, generates help locally, and creates
`releases/rDataReader.mltbx`. Python&reg; and markdown-it-py are build dependencies
only. Generated help uses this repository's stylesheet; no converter code,
third-party CSS, or JavaScript is packaged. Set `RDATA_PYTHON` if the Python
executable is not named `python` on PATH.

The archive explicitly includes runtime code, help, `README.md`, `LICENSE.txt`,
and `SECURITY.md`. The help build generates the package README from the
repository README and resolves its relative links to public URLs. Packaging
sets `ToolboxOptions.Readme` to that included file so File Exchange can read
the package description. Generated/downloaded datasets and test code are excluded.
Never save third-party numeric output into the distributed Getting Started
Live Script. Help generation does not execute examples. Run examples locally
to validate them without saving their output.

Inspect the actual archive for the README, package metadata, working help links,
runtime, license, and security statement before publication.
The existing tag-driven release workflow requires a separate release-tooling
review before the next release. Publication must use the retained, validated
archive unchanged, rather than rebuilding it after approval. Do not tag a new
release until that publication procedure is reviewed. GitHub&reg; publication
remains a separate authorized action.

The ordinary **Test** workflow checks source and uploads its generated test and
coverage reports. Release artifacts and local validation records are separate;
release-tooling changes are reviewed separately.

## Repository layout

The installer contains the reader and its help. The source repository also
contains the files needed to test and reproduce a release:

| Path | Purpose |
| --- | --- |
| `tbx/` | Reader functions and installed documentation |
| `docs/` | Repository guides, release notes, and the overview diagram |
| `tests/` | Regression tests, fixture generators, and validation downloads |
| `tools/` | Build/validation helpers, release checklist, Contents template, and Python build requirements |
| `buildfile.m` | Build-tool entry point for testing and packaging |
| `matlab.toml` | Development project paths and test folders |
| `.github/` | Automated tests, release publishing, and dependency updates |
| `.gitignore` | Excludes generated files and downloaded data from source control |
| `.gitattributes` | Consistent text line endings across platforms |

`tools/Contents.inc` is a build template, not a file that users run. The release
build stamps it with the version/date to create `tbx/rdatareader/Contents.m`,
which provides MATLAB's function and version listing. Only the generated
Contents.m is installed with the toolbox.

## Model object scope

[Model object support](docs/MODEL_ADAPTERS.md) describes the current limits of model
data import. Validate changes to that behavior against the originating
application, with explicit class/version and missing-value coverage.

## Handoff Checklist

Use the [release checklist](tools/RELEASE_CHECKLIST.md) before tagging a release.

- run `buildtool test`
- update the README support matrix when behavior changes
- update examples or troubleshooting notes when user-facing behavior changes

<!-- Copyright 2026 The MathWorks, Inc. -->
