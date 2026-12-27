<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->
<!-- vale Google.CodeLineLength = NO -->

# Pasqualina tools

Pure Blood command line tools for local Pasqualina models. The first tool edits English and Brazilian Portuguese to English text with Pasqualina 1.1 and reads the GGUF file directly. It doesn't use `llama.cpp` or another inference runtime at runtime.

Target model: [`marinarosa/pasqualina-1.1-GGUF`](https://huggingface.co/marinarosa/pasqualina-1.1-GGUF). The local default is `/home/marina/.local/share/pasqualina/models/pasqualina-1.1-q5_k_m.gguf`.

## Build

```sh
blood check
blood test
blood build pasqualina_tools.main -o pasqualina-tools --release
```

## Use

Edit text from an argument:

```sh
./pasqualina-tools edit "I intend to deliver the report until Friday. The team already reviewed the staging build."
```

Edit standard input with high-precision document mode:

```sh
printf 'I has a error.' | ./pasqualina-tools edit --document
```

The default prompt matches the model card:

```text
system: Edit the text for natural American English grammar and idiom using the fewest possible changes. If no changes are needed, output the text verbatim.
user: <text>
```

Greedy decoding uses temperature 0 and no repetition penalty. Stops are `</s>`, `<|im_end|>`, `\nuser:`, and `\nsystem:`.

## Options

- `--model PATH` selects a GGUF file.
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

Other commands: `info` prints model metadata and `tokenize` prints token IDs.

## Implementation

- GGUF v3 metadata, tensor table, and tokenizer parsing use the Blood `gguf` package.
- The tokenizer is byte-level BPE with the MiniCPM5 pre-tokenizer. It matched `llama-tokenize` on the standard prompt and mixed-script samples.
- Matrix kernels read Q5_K and Q6_K blocks directly and use SIMD batch kernels for verification.
- Prompt lookup decoding drafts continuations from earlier n-grams and verifies them in one batched forward pass.
- Guards protect inline code, URLs, emails, and handles, restore sentence case, strip role labels, and preserve digits.
- Edit-level majority voting selects spans that meet the majority threshold and resolves overlaps by vote count.

## Notes

See [NOTES.md](NOTES.md) for decisions, checks, and measurements.
