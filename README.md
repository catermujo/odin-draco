# odin-draco

Odin bindings for Google Draco's Unity C ABI.

Pinned source revision: `052a31124c75e64dfbf4f9bc0df066e626aeef41`.

Run `python3 build.py` to build both shared and static libraries for the host platform and architecture. Use
`--mode shared` or `--mode static` to build one variant, or `--verify-only` to check existing artifacts. Each build
combines Draco core with its C API wrapper and writes artifacts under the host platform and architecture directory.

Select linkage with `-define:DRACO_LINK=shared` or `-define:DRACO_LINK=static`.
