<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->
<!-- vale Google.CodeLineLength = NO -->

# Pasqualina tools

Pure Blood command line tools for local Pasqualina models. The first tool edits English and Brazilian Portuguese to English text with Pasqualina 1.1 and reads the GGUF file directly. It doesn't use `llama.cpp` or another inference runtime at runtime.

Target model: [`marinarosa/pasqualina-1.1-GGUF`](https://huggingface.co/marinarosa/pasqualina-1.1-GGUF).

## Install

Install the release binary with the installer:

```sh
curl -fsSL https://raw.githubusercontent.com/amphetamarina/pasqualina-tools/main/install.sh | bash
```

The installer downloads the binary for Linux x86-64, Linux arm64, or Windows x86-64 through Git Bash. It installs `pasqualina-tools` into `~/.pasqualina/bin` and adds that directory to your shell configuration. It doesn't download the model.

Options:

```text
-h, --help              Show installer help
-v, --version VERSION   Install a release tag, for example v0.1.0
-b, --binary PATH       Install a local binary
    --install-dir DIR   Install to another directory
    --no-modify-path    Don't update shell configuration files
    --no-verify         Skip SHA-256 checksum verification
```

You can also run the installer from a checkout:

```sh
bash install.sh
```

Windows users can download `pasqualina-tools-windows-x86_64.exe` from the [releases page](https://github.com/amphetamarina/pasqualina-tools/releases).

## First run and the model

The first command that loads the model downloads the 787 MB `pasqualina-1.1-q5_k_m.gguf` file from Hugging Face into the user data directory:

- Linux: `~/.local/share/pasqualina/models/pasqualina-1.1-q5_k_m.gguf`
- Windows: `%LOCALAPPDATA%\pasqualina\models\pasqualina-1.1-q5_k_m.gguf`

The binary requires `curl` for the one-time download. Later runs use the local file and don't check for updates.

Use an existing model file with `--model PATH`, or set `PASQUALINA_MODEL` to choose the default path. Set `PASQUALINA_MODEL_URL` to download from another URL on first use.

## Use

Edit a sentence:

```sh
pasqualina-tools edit "I intend to deliver the report until Friday. The team already reviewed the staging build."
```

Edit standard input:

```sh
printf 'I has a error.' | pasqualina-tools edit
```

Use document mode with edit-level majority voting over five candidates:

```sh
printf 'I has a error.' | pasqualina-tools edit --document
```

For fast repeated use, run the resident server in one terminal:

```sh
pasqualina-tools serve --port 18422
```

Send edits to it from another terminal:

```sh
pasqualina-tools edit --server http://127.0.0.1:18422 "I has a error."
```

Or set `PASQUALINA_SERVER=http://127.0.0.1:18422` and use `pasqualina-tools edit` normally. The server keeps the model mapped, reuses the KV cache and prompt prefixes, and repacks weights for SIMD inference once at startup. It uses about 1.7 GB of resident memory.

Check the installed version and model metadata:

```sh
pasqualina-tools --version
pasqualina-tools info
```

Inspect tokenization:

```sh
pasqualina-tools tokenize "I has a error."
```

The default prompt matches the model card:

```text
system: Edit the text for natural American English grammar and idiom using the fewest possible changes. If no changes are needed, output the text verbatim.
user: <text>
```

Greedy decoding uses temperature 0 and no repetition penalty. Stops are `</s>`, `<|im_end|>`, `\nuser:`, and `\nsystem:`.

## Options

- `--model PATH` selects a GGUF file. Missing explicit paths fail instead of downloading.
- `--max-tokens N` limits generated tokens. The default is 384.
- `--temperature F` selects sampling temperature. The default is 0.
- `--pld` and `--no-pld` turn prompt lookup decoding on or off. It's on by default for greedy decoding.
- `--lookahead N` and `--ngram N` tune prompt lookup decoding.
- `--majority K` runs K candidates and applies edit-level majority voting.
- `--document` enables document mode with K=5 and temperature 0.35.
- `--guards` and `--no-guards` turn the paragraph guards on or off. Guards are on by default.
- `--seed N` sets the sampling seed.
- `--json` emits one JSON object with input, output, and stats.
- `--stats` prints generation and prompt lookup stats to standard error.
- `--server URL` sends the edit to a running `serve` process.
- `serve [--port PORT]` starts the local HTTP server with `/health` and `POST /edit`.

Run `pasqualina-tools edit --help` for the edit option summary.

## Build from source

Requirements are Blood 0.0.25 or newer and Clang 16 or newer.

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh -o /tmp/blood-install.sh
sh /tmp/blood-install.sh
export PATH="$HOME/.blood/bin:$PATH"

./scripts/pasqualina-tools check
./scripts/pasqualina-tools build
./target/pasqualina-tools --version
```

On Windows, install Blood with its PowerShell installer and build from a Visual Studio developer shell with Clang and `lld-link.exe` on `PATH`:

```powershell
& "$env:LOCALAPPDATA\Programs\Blood\bin\blood.exe" pkg fetch
& "$env:LOCALAPPDATA\Programs\Blood\bin\blood.exe" check
& "$env:LOCALAPPDATA\Programs\Blood\bin\blood.exe" test
& "$env:LOCALAPPDATA\Programs\Blood\bin\blood.exe" build pasqualina_tools.main -o target\pasqualina-tools.exe --release
```

## Releases

The `Release` GitHub Actions workflow builds binaries for Linux x86-64, Linux arm64, and Windows x86-64. Pushing a tag such as `v0.1.0` publishes the binaries and `SHA256SUMS.txt` to a GitHub Release. The installer uses those release assets.

## Project layout

- `src/core/` holds shared errors, byte reads, and ASCII predicates.
- `src/model/` holds GGML constants, GGUF loading, tokenizer, and quantized kernels.
- `src/infer/` holds the transformer forward pass, decoding, guards, voting, and tests.
- `src/cli/` holds command line parsing and output.
- `scripts/pasqualina-tools` runs the development gate and release build.
- `AGENTS.md`, `ARCHITECTURE.md`, and `docs/style.md` record the repository rules and design.

Magic numbers live in named constants. Format geometry lives in `src/model/ggml.blood`. Kernel thresholds live in `src/model/quant.blood`. Defaults live in `GenConfig` and `EditOptions`.

## Implementation

- GGUF v3 metadata, tensor table, and tokenizer parsing use the Blood `gguf` package.
- The tokenizer is byte-level BPE with the MiniCPM5 pre-tokenizer. It matched `llama-tokenize` on the standard prompt and mixed-script samples.
- Matrix kernels read Q5_K and Q6_K blocks directly. The server packs quantized weights for SIMD Q5_K/Q6_K inference with quantized activations.
- The GGUF file is memory-mapped. A resident session reuses the KV cache and prompt prefixes across requests.
- Prompt lookup decoding is adaptive and shuts off after repeated early rejections. In packed server mode it stays off because verification costs more than it saves on short edits.
- Guards protect inline code, URLs, emails, and handles, restore sentence case, strip role labels, and preserve digits.
- Edit-level majority voting selects spans that meet the majority threshold and resolves overlaps by vote count.

## Limits

- The engine supports the Q5_K_M Q5_K and Q6_K model tensors. Other quantizations fail with a clear error.
- Full Unicode NFC normalization from the Python guards isn't implemented yet.
- Majority voting uses an LCS edit diff instead of Python `difflib`.

See [NOTES.md](NOTES.md) for decisions, checks, and measurements.
