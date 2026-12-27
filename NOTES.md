<!-- vale Vale.Spelling = NO -->
<!-- vale Google.Acronyms = NO -->

# Pasqualina tools notes

This file records decisions, checks, and observations for the Pasqualina tools project.

## 2026-12-27

- Started `pasqualina-tools` as a Blood package for local Pasqualina model tools. The first tool is a pure Blood command line editor for Pasqualina 1.1.
- Target model: `marinarosa/pasqualina-1.1-GGUF` Q5_K_M at `/home/marina/.local/share/pasqualina/models/pasqualina-1.1-q5_k_m.gguf`, 786,856,224 bytes. The local file matches the published Hugging Face size. The model card recommends Q5_K_M as the compact sweet spot and Q8_0 as the lossless default.
- Runtime rule: no `llama.cpp` or other inference runtime at runtime. The Blood tool reads the GGUF file directly, tokenizes with the embedded GPT-2 style BPE vocabulary, runs the Llama transformer, and performs decoding in Blood. The preinstalled `llama.cpp` binaries serve only as an offline reference oracle during development.
- Model facts from the GGUF header and model card: 24 layers, hidden size 1536, 16 query heads, 2 key and value heads, head dimension 128, intermediate size 4608, context length 131072, vocabulary 130560, RMS epsilon 1e-6, RoPE theta 5000000. Tensor quantization uses Q5_K and Q6_K for this file.
- Prompt contract from the model card: one system prompt, `Edit the text for natural American English grammar and idiom using the fewest possible changes. If no changes are needed, output the text verbatim.`, followed by the user text. Prompt layout is `system: <prompt>\nuser: <text>\n`, with the model BOS token prepended. Greedy decoding uses temperature 0 and repetition penalty 1.0. Stop tokens are `</s>` token 1, `<|im_end|>` token 130073, and the text stops `\nuser:` and `\nsystem:`. Default output limit is 384 tokens.
- First tool features: prompt lookup decoding for greedy editing, optional edit-level majority voting with `k=5` for document mode, and paragraph-aware guards ported from the Pasqualina 1.1 Python reference.
- Development order: model loader and inspection, tokenizer parity with `llama-tokenize`, dequantization and matrix kernels, forward pass parity with greedy reference output, prompt lookup decoding with batched verification, guards, majority voting, then command line polish and tests.
- Implemented Q5_K and Q6_K dequantization and matrix kernels in Blood, the Llama transformer with grouped-query attention and RoPE, and batched forward execution. Greedy generation matched the 17-token reference edit exactly: `I intend to deliver the report by Friday. The team already reviewed the staging build.`
- Added guards ported from `guards.py` for protected spans, case restoration, role stripping, and digit preservation. Added edit-level majority voting ported from `voting.py`. Ten pure unit tests pass with `blood test`.
- Added prompt lookup decoding with batched verification and SIMD batch kernels. Added parallel row workers through `std.tasks.PoolTasks`. On the clean three-sentence paragraph the command line edit took about 5.7 seconds with prompt lookup decoding and about 9.0 seconds without it on this 12-thread host, with identical output.
- Command line modes: `edit` with `--model`, `--max-tokens`, `--temperature`, `--pld` and `--no-pld`, `--lookahead`, `--ngram`, `--majority`, `--document`, `--seed`, `--guards` and `--no-guards`, `--json`, and `--stats`. Input comes from positional text or standard input.
- Measured prompt lookup decoding on the five-sentence clean paragraph: 7.4 seconds with prompt lookup decoding and 15.1 seconds with `--no-pld`, about 2.0 times faster on this 12-thread host, with identical output. Document mode with `--document` and `k=5` returned `I have an error.` for `I has a error.` in about 17 seconds total.
- Current limits: the engine validates Q5_K and Q6_K model tensors and rejects other quantizations with a clear error. Full Unicode NFC normalization from the Python guards isn't implemented yet. Guards use ASCII case conversion for all-caps restoration. Majority voting uses an LCS edit diff instead of Python `difflib`.
- Checks run: `blood check`, `blood test` with 10 passing tests, `blood lint` with exit code 0 and 2 remaining style advice entries, release build, exact greedy output parity, `--json`, `--stats`, standard input, `--document`, `--no-guards`, and invalid option handling.
