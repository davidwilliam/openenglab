"""Copy a GGUF file of DeepSeek-Prover-V2-7B and add the YaRN RoPE scaling that the upstream
configuration declares (factor 16, original context 4,096, beta 32 and 1). Weights, tokenizer and
chat template are copied unchanged.

    pip install gguf
    python add-yarn.py <input.gguf> <output.gguf>
    ollama create openenglab/deepseek-prover-v2-7b-yarn:q4_k_m -f Modelfile   # FROM <output.gguf>
"""
import sys, gguf
from gguf.scripts.gguf_new_metadata import copy_with_new_metadata, MetadataDetails
src, dst = sys.argv[1], sys.argv[2]
reader = gguf.GGUFReader(src, 'r')
arch = reader.fields['general.architecture'].contents()
T = gguf.GGUFValueType
new = {
    f'{arch}.rope.scaling.type': MetadataDetails(T.STRING, 'yarn'),
    f'{arch}.rope.scaling.factor': MetadataDetails(T.FLOAT32, 16.0),
    f'{arch}.rope.scaling.original_context_length': MetadataDetails(T.UINT32, 4096),
    f'{arch}.rope.scaling.yarn_beta_fast': MetadataDetails(T.FLOAT32, 32.0),
    f'{arch}.rope.scaling.yarn_beta_slow': MetadataDetails(T.FLOAT32, 1.0),
}
writer = gguf.GGUFWriter(dst, arch=arch, endianess=reader.endianess)
copy_with_new_metadata(reader, writer, new, [])
