# models.dev catalog snapshot

- Source: https://models.dev/api.json
- Extracted: 2026-12-18
- License: MIT (https://github.com/sst/models.dev/blob/dev/LICENSE)
- Generator: `dart run tool/build_model_catalog.dart`

This directory contains a pruned copy of the models.dev catalog used as the
default data layer for context windows, model capabilities, and direct-provider
unit pricing estimates. Only the fields OmniChat consumes are kept; names,
descriptions, families, and release metadata are discarded. Pricing (`cost`) is
retained only for direct official providers (`openai`, `anthropic`, `google`,
`mistral`, `xai`) and is used for reference estimates only.

The snapshot is a build artifact. Do not edit `models_dev.json` by hand — rerun
the generator instead. The app refresh path downloads the same upstream file
at runtime and prunes it with the same rules.
