<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->
<!-- vale Google.CodeLineLength = NO -->

# Architecture

The tool reads a GGUF model directly and runs Pasqualina 1.1 inference in Blood. It has no runtime dependency on `llama.cpp` or another inference engine.

## Data flow

1. `src/cli/main.blood` parses `edit`, `info`, and `tokenize` arguments and resolves the model path.
2. `ensure_model` downloads the default Q5_K_M GGUF on first use when the file is missing.
3. `src/model/model.blood` validates the header, loads metadata and tensor references, and builds layer weights.
4. `src/model/tokenizer.blood` loads the embedded MiniCPM5 byte-level BPE vocabulary and merge ranks.
5. `src/model/quant.blood` streams Q5_K and Q6_K blocks into dot products and batched SIMD matrix kernels.
6. `src/infer/inference.blood` runs the transformer forward pass with RoPE, grouped-query attention, and a KV cache.
7. `src/infer/decode.blood` generates tokens with greedy or sampled decoding. Greedy editing uses prompt lookup decoding with batched verification.
8. `src/infer/guards.blood` protects inline code, URLs, emails, and handles, restores sentence case, removes role labels, and checks digits.
9. `src/infer/voting.blood` applies edit-level majority voting for document mode.

## Folders

| Folder | Responsibility |
|---|---|
| `src/core/` | Shared failure type, byte reads, half conversion, and ASCII predicates |
| `src/model/` | GGML constants, GGUF loading, tokenizer, quantization, and matrix kernels |
| `src/infer/` | KV cache, forward pass, decoding, guards, voting, and tests |
| `src/cli/` | Command line options, first-run download, JSON, and stats output |

All code uses the `pasqualina_tools` namespace. Folders group by capability, so a helper lives with the data it owns instead of in a shared grab bag.

## Constants and configuration

- Format geometry such as block sizes, offsets, and tensor type tags lives in `src/model/ggml.blood`.
- Algorithm thresholds such as SIMD lanes, parallel cutoffs, and chunk sizes live at the top of `src/model/quant.blood`.
- Decoder defaults and document-mode values live in `src/infer/decode.blood`.
- Command-line limits such as the standard input cap and seed stride live in `src/cli/main.blood`.
- Runtime choices pass through `GenConfig` and `EditOptions` instead of positional flags.

## Release

The `Release` GitHub Actions workflow builds four binaries for Linux x86-64, Linux arm64, macOS arm64, and Windows x86-64. Pushing a `v*` tag publishes the binaries and `SHA256SUMS.txt` to a GitHub Release. `install.sh` fetches the matching asset, verifies the checksum, and adds `~/.pasqualina/bin` to the PATH. The model isn't part of the installer.
