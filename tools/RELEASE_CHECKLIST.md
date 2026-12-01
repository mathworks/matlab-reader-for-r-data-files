# Release Checklist

Use this checklist to prepare the final source and archive before publication.

## Public content

- State the requirements consistently: MATLAB R2023a or later; Windows, Linux,
  or macOS; no additional MATLAB products or third-party software required.
- Keep functional/resource limits, unsupported R&reg; representations, and the
  performance implications of large compressed imports documented.
- Keep validation matrices, detailed test/coverage results, review findings,
  and internal release decisions outside public-facing documentation.
- Keep the Open in MATLAB&reg; Online&trade; link and GitHub&reg; destination correct.
- Confirm source/help copyright and product-name notices are consistent.
- Prepare concise user-facing version 0.2.0 notes describing capabilities and benefits.
- Keep downloaded third-party data and saved example output out of the package.

## Final archive

- Build the final version once with the existing toolbox UUID and R2023a minimum.
- Check toolbox metadata for Windows, Linux, and macOS support and no additional
  product/software dependencies.
- Record the final source commit and archive SHA-256 privately.
- Match runtime contents against the reviewed source; check the included README,
  license, security statement, generated HTML help, search index, and Getting Started.
- Validate installation/runtime using that exact archive and retain the results
  privately. Complete the agreed release checks without adding new requirements.
- Preserve the validated archive unchanged and identify it clearly for publication.

## Publication

- Obtain approval for the final source, release notes, documentation, and archive.
- Preserve the existing public Git history when promoting reviewed source.
- Verify the recorded SHA-256 immediately before uploading rDataReader.mltbx.
- Publish the retained validated archive with the approved notes and version 0.2.0.
  Do not rebuild it in a tag workflow or substitute another CI-generated artifact.
- Download the published asset and compare its SHA-256 with the validated archive.
- Keep detailed validation/review records and private tooling outside release assets.

<!-- Copyright 2026 The MathWorks, Inc. -->
