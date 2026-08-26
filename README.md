# odin-draco

Odin bindings for Google Draco's Unity C ABI.

Pinned source revision: `052a31124c75e64dfbf4f9bc0df066e626aeef41`.

`build.sh` / `build.bat` produce shared libraries. `build_static.sh` / `build_static.bat` produce static libraries.
Each build combines Draco core with its C API wrapper and writes artifacts under the host platform and architecture
directory.

Select linkage with `-define:DRACO_LINK=shared` or `-define:DRACO_LINK=static`.
