<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->
<!-- vale Google.CodeLineLength = NO -->

# Pasqualina tools: rules for agents

Pure Blood command line tools for local Pasqualina models. The first tool is a GGUF editor for Pasqualina 1.1 with prompt lookup decoding, paragraph guards, and optional edit-level majority voting.

- **Skill:** read the `blood` skill and `blood guide` for syntax and standard library signatures.
- **Map:** read [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/style.md](docs/style.md) before moving code or adding a module.
- **Gate:** run `./scripts/pasqualina-tools check` before calling work done. It runs `blood pkg fetch`, `blood check`, `blood test`, `blood lint`, and `bash -n install.sh`.
- **Release:** the `Release` workflow builds Linux x86-64, Linux arm64, macOS arm64, and Windows x86-64 binaries from version tags. The installer downloads only the binary. The model GGUF downloads on first use.

## Layout

- `src/core/`: shared error type, byte reads, half conversion, and ASCII predicates.
- `src/model/` holds GGML constants, GGUF model loading, tokenizer, and quantized matrix kernels.
- `src/infer/`: transformer state and forward pass, decoding, guards, majority voting, and tests.
- `src/cli/`: command line parsing and dispatch.
- Tests are plural `*_tests.blood` files with zero `pub` items.
- `scripts/pasqualina-tools` is the development gate and build wrapper.
- `install.sh` is the end-user binary installer.

## Style rules

- Follow Blood's normative style guide. Write explicit `pub` or `priv` on every item and field.
- Use `let`, never `let mut`. Omit trailing semicolons. Use leading-dot variants and `Option<T>` rather than sentinels.
- Use closed suffixes: `Options`, `Config`, `Error`, `Stats`, `Result`, `Ref`. Don't abbreviate parameters to `cfg` or `opts`.
- Any call with three or more options takes a defaulted `Options` or `Config` struct.
- Name magic numbers as module constants at the top of the owning file. Keep format geometry in `src/model/ggml.blood`, algorithm thresholds in the module that uses them, and document defaults in `GenConfig` and `EditOptions`.
- Keep public functions under six parameters. Prefer methods on the owning type for repeated behavior.
- Every caught error names its variant and either reports it or re-raises it.
- Keep files focused by capability and under 750 lines. Add a `///` contract header at the top of each file.
- Tests use sentence titles, real inputs, and one behavior per test.

## Runtime rules

- Inference runs in Blood only. Don't add `llama.cpp`, Python, or another inference runtime.
- Supported tensors are Q5_K and Q6_K for the Q5_K_M model. Reject other quantizations with a clear error.
- `install.sh` never downloads the model. The first command that needs the model downloads the Q5_K_M GGUF unless `--model` points to an existing file.
