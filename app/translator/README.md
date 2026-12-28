# Offline translation

This C++17 library runs the English–Czech and Czech–English models of Firefox Translations. It needs only the standard library and the operating system, and reads the unpacked files through read-only mappings.

* Marian weights in 8-bit integers with stored activation multipliers: a transformer encoder of 6 layers and an SSRU decoder of 4
* Marian's binary lexical shortlist, which limits each sentence to likely words
* a SentencePiece unigram vocabulary with 32,000 entries, its normalization map and byte fallback

It supports only the two "base" models that the app downloads. It checks their structure, not their content: the app verifies the SHA-256 of every download.

## Build and use

The shared library `easydict_translate` needs CMake 3.18 or later. See `translate.h` for its C API. A nonzero cancellation flag stops the translation; any thread may set it, and it must exist until the call returns. Detecting the language needs no model: it compares pairs of letters and a few common words. `data/tools/generate_letter_pairs.py` generates `letter_pairs.h` from the word frequencies of [wordfreq](https://github.com/rspeer/wordfreq) (CC BY-SA 4.0).

```sh
cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release -DTRANSLATOR_CLI=ON -DTRANSLATOR_TESTS=ON
cmake --build "$build"
ctest --test-dir "$build" --output-on-failure
"$build/easydict-translate" ~/.local/share/one.jiri.easydict/translation/en-cs < input.txt
```

The command-line program is optional and takes the folder of one model. The tests need no model. Add `-DTRANSLATOR_MODELS="$HOME/.local/share/one.jiri.easydict/translation"` to test both models as the app stores them.

## Verification

Taken line by line, 2,618 of 2,624 translations of FLORES and of fiction are the same as those of Mozilla's own engine at revision `69c16b73`. In the others, a float crosses a rounding boundary during quantization. SentencePiece 0.2.3 split all 4,865 test inputs in the same way. Literal control symbols such as `</s>` are deliberately ordinary text here.

On a BOOX Leaf2 (four Cortex-A53 class cores), one call for a sentence of 20 words takes about 0.2 s, or 0.4 s when the files are not cached yet. A page of 900 words takes about 3 s. The library allocates about 7 MB during that and maps the 36 MB of model files.
