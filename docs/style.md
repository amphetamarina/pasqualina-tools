<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->
<!-- vale Google.CodeLineLength = NO -->

# Style and layout guide

This project follows the Blood style guide and borrows the strongest conventions from the Bloodshot repository. It also replaces Bloodshot's scattered literal numbers with named constants and defaulted option structs.

## Visibility and surface

- Mark every item and field with `pub` or `priv`.
- Use `Options` for per-call settings, `Config` for decode and generation setup, `Error` for failures, and `Stats` for counters.
- Keep public functions under six parameters. Three or more options belong in a defaulted struct.
- Don't abbreviate names such as `cfg`, `opts`, `err`, or `info` in public signatures.

## Constants instead of magic numbers

- Put format geometry in `src/model/ggml.blood`, including block sizes, byte offsets, bit masks, and tensor type tags.
- Put kernel thresholds in `src/model/quant.blood`, including SIMD width, batch width, parallel cutoffs, and row chunk sizes.
- Put decoder defaults and document settings in `src/infer/decode.blood`.
- Put command-line limits in `src/cli/main.blood`.
- Use literal indexes like `0` and `1` and single-byte delimiters in local loops. Give any repeated threshold or protocol number a name.

## Errors and effects

- A caught error names its variant and reports it or re-raises it.
- Keep file and process effects at the command-line edge. Model, tokenizer, quantized kernels, guards, and voting stay pure except the model loader and first-run download.
- Model loading and decoding validate inputs and fail with `ToolError` instead of trapping.

## Files and tests

- Each folder groups one capability and stays under 25 files, with a target of about 15. Files stay under 750 lines and open with a `///` contract header.
- Namespaces stay in `pasqualina_tools`. Folder structure shows capability boundaries.
- Tests live beside their modules in plural `*_tests.blood` files, export nothing, and use sentence titles with one behavior per test.
- Run `./scripts/pasqualina-tools check` before committing.
