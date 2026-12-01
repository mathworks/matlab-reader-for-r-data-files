# Development

This repository implements MATLAB&reg; Reader for R&reg; Data Files. Runtime
requirements and supported representations are in [README.md](README.md) and
[compatibility](docs/COMPATIBILITY.md). Development tools are not runtime dependencies.

## Source setup

Use MATLAB R2026b for the TOML development project, help generation, and packaging:

```matlab
openProject("matlab.toml")
```

Rscript is used to regenerate fixtures and run independent R comparisons.
Install fixture packages in a development library with:

```text
Rscript tools/install_fixture_packages.R
```

Set RDATA_RSCRIPT to an executable path and R_LIBS_USER to that library when
needed. Generated fixtures, downloaded corpora, and reports are ignored by Git.
The corpus helper verifies downloaded byte counts and SHA-256 hashes:

```matlab
rdata.test.downloadValidationCorpus()
```

## Tests and builds

```matlab
buildtool test
buildtool testall
```

The default task excludes Slow-tagged tests. Testall includes them. Results are
written under public/ as local build output, not public-facing documentation.
Keep detailed validation, coverage, review, and release records separately.

On R2023a, use a disposable checkout and create a project before testing:

```matlab
project = matlab.project.createProject(Folder=pwd, Name="rdatareader");
addPath(project, fullfile(pwd,"tbx","rdatareader"));
addPath(project, fullfile(pwd,"tbx","doc"));
addPath(project, fullfile(pwd,"tests"));
```

Before building static help, install the development-only Python&reg; dependency:

```text
python -m pip install -r tools/requirements-build.txt
```

Build version 0.2.0 from the R2026b project:

```matlab
setenv("RDATAREADER_VERSION","v0.2.0")
buildtool archive
```

Version 0.2.0 is the build default. RDATAREADER_VERSION can override it for a
subsequent explicit release build. The archive task runs the complete tests and
static checks, generates help, and writes releases/rDataReader.mltbx. It stamps
tools/Contents.inc into the generated runtime Contents.m; the toolbox identity
UUID remains fixed across versions. Set RDATA_PYTHON if Python has another name.

## Publication of the validated archive

Use the [release checklist](tools/RELEASE_CHECKLIST.md). After building, record the
source commit and archive SHA-256, verify package contents, and validate installation
against that exact archive. Preserve the resulting file unchanged for publication.

Publishing is a separate authorized action. Promote reviewed source into the
existing public checkout while preserving its history. Verify the recorded archive
hash immediately before upload; upload that file as rDataReader.mltbx with the
prepared user-facing release notes. Do not rebuild an archive after validation or
use a new CI build as the release asset. This repository has no tag-triggered
release-build workflow. GitHub&reg; release creation and asset upload are explicit
operations using the approved source/tag and the retained validated artifact.

## Layout

| Path | Purpose |
| --- | --- |
| tbx/ | Distributable reader and help |
| docs/ | Requirements, functional guides, and release notes |
| tests/ | Regression tests and development fixture/benchmark tools |
| tools/ | Build helpers, Contents template, and release checklist |
| buildfile.m | Testing and packaging entry point |
| matlab.toml | Development paths and test folders |
| .github/ | Routine source tests and dependency update configuration |

No generated datasets, test results, internal notes, credentials, or agent tooling
belong in release archives. Getting Started and generated help must not retain
saved third-party outputs. Build help without executing the examples.

<!-- Copyright 2026 The MathWorks, Inc. -->
