#!/usr/bin/env python3
"""Build Google Draco C API native libraries for odin-draco."""

from __future__ import annotations

import argparse
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

UPSTREAM_REMOTE = "https://github.com/google/draco.git"
UPSTREAM_REVISION = "052a31124c75e64dfbf4f9bc0df066e626aeef41"

DARWIN_INSTALL_NAME = "@rpath/libdraco_c.dylib"


def run_cmd(
    cmd: list[str],
    cwd: Path | None = None,
    capture: bool = False,
    input_text: str | None = None,
    dry_run: bool = False,
) -> subprocess.CompletedProcess[str]:
    if dry_run:
        prefix = f"(cwd={cwd}) " if cwd is not None else ""
        print(f"[dry-run] {prefix}{' '.join(cmd)}")
        return subprocess.CompletedProcess(cmd, 0, "", "")
    try:
        return subprocess.run(
            cmd,
            cwd=cwd,
            check=True,
            text=True,
            input=input_text,
            capture_output=capture,
        )
    except FileNotFoundError as exc:
        raise SystemExit(f"Required executable not found: {cmd[0]}") from exc
    except subprocess.CalledProcessError as exc:
        details = ""
        if capture:
            stderr = (exc.stderr or "").strip()
            stdout = (exc.stdout or "").strip()
            details = f"\n{stderr or stdout}" if (stderr or stdout) else ""
        raise SystemExit(f"Command failed ({exc.returncode}): {' '.join(cmd)}{details}") from exc


def detect_os() -> str:
    system = platform.system().lower()
    if system == "darwin":
        return "darwin"
    if system == "linux":
        return "linux"
    if system == "windows":
        return "windows"
    raise SystemExit(f"Unsupported host OS: {platform.system()}")


def normalize_arch(raw_arch: str, host_os: str) -> str:
    arch = raw_arch.strip().lower()
    if arch in {"x86_64", "amd64", "x64"}:
        return "x64"
    if arch in {"aarch64", "arm64"}:
        return "arm64"
    if host_os == "windows" and arch == "x86":
        return "x64"
    raise SystemExit(f"Unsupported architecture: {raw_arch}")


def detect_arch(host_os: str, arch_override: str | None) -> str:
    if arch_override:
        return normalize_arch(arch_override, host_os)
    if host_os == "windows":
        raw = os.environ.get("VSCMD_ARG_TGT_ARCH") or os.environ.get("PROCESSOR_ARCHITECTURE") or platform.machine()
    else:
        raw = platform.machine()
    return normalize_arch(raw, host_os)


def git_stdout(repo_dir: Path, *args: str) -> str:
    result = run_cmd(["git", "-C", str(repo_dir), *args], capture=True)
    return result.stdout.strip()


def ensure_upstream_source(source_dir: Path, remote: str, revision: str, dry_run: bool = False) -> None:
    if source_dir.exists():
        if not (source_dir / ".git").exists():
            raise SystemExit(f"Upstream source directory exists but is not a git repository: {source_dir}")
        status = git_stdout(source_dir, "status", "--porcelain")
        if status:
            raise SystemExit(
                f"Upstream source directory has uncommitted changes: {source_dir}\n"
                "Clean or remove it before rebuilding."
            )
        head = git_stdout(source_dir, "rev-parse", "HEAD")
        if head != revision:
            print(f"Updating {source_dir.name} to {revision}...")
            has_local = subprocess.run(
                ["git", "-C", str(source_dir), "rev-parse", "--verify", f"{revision}^{{commit}}"],
                check=False,
                text=True,
                capture_output=True,
            ).returncode == 0
            if has_local:
                run_cmd(["git", "-C", str(source_dir), "checkout", "--detach", revision], dry_run=dry_run)
            else:
                run_cmd(["git", "-C", str(source_dir), "fetch", "--depth=1", "origin", revision], dry_run=dry_run)
                run_cmd(["git", "-C", str(source_dir), "checkout", "--detach", "FETCH_HEAD"], dry_run=dry_run)
        return

    print(f"Cloning {remote} into {source_dir}...")
    run_cmd(["git", "clone", "--depth=1", "--no-tags", remote, str(source_dir)], dry_run=dry_run)
    if dry_run:
        run_cmd(["git", "-C", str(source_dir), "fetch", "--depth=1", "origin", revision], dry_run=True)
        run_cmd(["git", "-C", str(source_dir), "checkout", "--detach", "FETCH_HEAD"], dry_run=True)
        return
    head = git_stdout(source_dir, "rev-parse", "HEAD")
    if head != revision:
        run_cmd(["git", "-C", str(source_dir), "fetch", "--depth=1", "origin", revision])
        run_cmd(["git", "-C", str(source_dir), "checkout", "--detach", "FETCH_HEAD"])


def find_build_file(build_dir: Path, preferred: Path, filename: str) -> Path:
    if preferred.is_file():
        return preferred
    for candidate in sorted(build_dir.rglob(filename)):
        if candidate.is_file():
            return candidate
    raise SystemExit(f"Expected build output missing: {filename} in {build_dir}")


def expected_artifacts(output_dir: Path, host_os: str, mode: str) -> list[Path]:
    modes = ("shared", "static") if mode == "all" else (mode,)
    files: list[Path] = []
    for item in modes:
        if host_os == "darwin":
            if item == "shared":
                files.append(output_dir / "libdraco_c.dylib")
            else:
                files.append(output_dir / "draco_c.darwin.a")
        elif host_os == "linux":
            if item == "shared":
                files.append(output_dir / "libdraco_c.so")
            else:
                files.append(output_dir / "draco_c.linux.a")
        elif host_os == "windows":
            if item == "shared":
                files.extend([output_dir / "draco_c.dll", output_dir / "draco_c.lib"])
            else:
                files.append(output_dir / "draco_c_static.lib")
    return files


def ensure_darwin_install_name(dylib_path: Path, dry_run: bool = False) -> None:
    if dry_run:
        print(f"[dry-run] Verify install name {DARWIN_INSTALL_NAME} on {dylib_path}")
        return
    result = run_cmd(["otool", "-D", str(dylib_path)], capture=True)
    lines = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    current_id = lines[1] if len(lines) >= 2 else ""
    if current_id != DARWIN_INSTALL_NAME:
        print(f"Setting install name on {dylib_path.name} ({current_id or '<empty>'} -> {DARWIN_INSTALL_NAME})...")
        run_cmd(["install_name_tool", "-id", DARWIN_INSTALL_NAME, str(dylib_path)])


def resolve_msvc_tool(tool_name: str) -> str:
    cl_path = shutil.which("cl.exe") or shutil.which("cl")
    if cl_path:
        candidate = Path(cl_path).resolve().parent / tool_name
        if candidate.is_file():
            return str(candidate)
    return tool_name


def combine_static_libs(
    c_api_lib: Path,
    core_lib: Path,
    output_path: Path,
    host_os: str,
    dry_run: bool = False,
) -> None:
    if not dry_run and output_path.exists():
        output_path.unlink()
    if host_os == "darwin":
        run_cmd(["libtool", "-static", "-o", str(output_path), str(c_api_lib), str(core_lib)], dry_run=dry_run)
    elif host_os == "linux":
        mri_script = f"create {output_path}\naddlib {c_api_lib}\naddlib {core_lib}\nsave\nend\n"
        run_cmd(["ar", "-M"], input_text=mri_script, dry_run=dry_run)
        run_cmd(["ranlib", str(output_path)], dry_run=dry_run)
    elif host_os == "windows":
        lib_exe = resolve_msvc_tool("lib.exe")
        run_cmd([lib_exe, "/nologo", f"/OUT:{output_path}", str(c_api_lib), str(core_lib)], dry_run=dry_run)
    else:
        raise SystemExit(f"Unsupported host OS: {host_os}")


def build_variant(
    base_dir: Path,
    output_dir: Path,
    host_os: str,
    arch: str,
    mode: str,
    jobs: int,
    dry_run: bool = False,
) -> None:
    build_dir = base_dir / f"build_{mode}_{host_os}_{arch}"
    shared_flag = "ON" if mode == "shared" else "OFF"

    configure_cmd = [
        "cmake",
        "-S",
        str(base_dir),
        "-B",
        str(build_dir),
        "-DCMAKE_BUILD_TYPE=Release",
        f"-DDRACO_C_SHARED={shared_flag}",
    ]
    if host_os == "windows":
        configure_cmd.extend(["-A", arch])

    print(f"Configuring {mode} Draco C API in {build_dir.name}...")
    run_cmd(configure_cmd, dry_run=dry_run)

    build_cmd = [
        "cmake",
        "--build",
        str(build_dir),
        "--target",
        "draco_c",
        "--config",
        "Release",
        "--parallel",
        str(jobs),
    ]
    print(f"Building {mode} Draco C API ({jobs} jobs)...")
    run_cmd(build_cmd, dry_run=dry_run)

    if not dry_run:
        output_dir.mkdir(parents=True, exist_ok=True)

    if mode == "shared":
        if host_os == "darwin":
            src = build_dir / "libdraco_c.dylib"
            dst = output_dir / "libdraco_c.dylib"
            if dry_run:
                print(f"[dry-run] copy {src} -> {dst}")
            else:
                if not src.is_file():
                    raise SystemExit(f"Expected build output missing: {src}")
                shutil.copy2(src, dst)
            ensure_darwin_install_name(dst, dry_run=dry_run)
        elif host_os == "linux":
            src = build_dir / "libdraco_c.so"
            dst = output_dir / "libdraco_c.so"
            if dry_run:
                print(f"[dry-run] copy {src} -> {dst}")
            else:
                if not src.is_file():
                    raise SystemExit(f"Expected build output missing: {src}")
                shutil.copy2(src, dst)
        elif host_os == "windows":
            if dry_run:
                print(f"[dry-run] copy draco_c.dll and draco_c.lib from {build_dir} -> {output_dir}")
            else:
                dll_src = find_build_file(build_dir, build_dir / "Release" / "draco_c.dll", "draco_c.dll")
                lib_src = find_build_file(build_dir, build_dir / "Release" / "draco_c.lib", "draco_c.lib")
                shutil.copy2(dll_src, output_dir / "draco_c.dll")
                shutil.copy2(lib_src, output_dir / "draco_c.lib")
        else:
            raise SystemExit(f"Unsupported host OS: {host_os}")
    else:
        if host_os in {"darwin", "linux"}:
            c_api_lib = build_dir / "libdraco_c.a"
            core_lib = build_dir / "draco" / "libdraco.a"
            output_path = output_dir / f"draco_c.{host_os}.a"
            if not dry_run:
                if not c_api_lib.is_file():
                    raise SystemExit(f"Expected build output missing: {c_api_lib}")
                if not core_lib.is_file():
                    raise SystemExit(f"Expected build output missing: {core_lib}")
            combine_static_libs(c_api_lib, core_lib, output_path, host_os, dry_run=dry_run)
        elif host_os == "windows":
            output_path = output_dir / "draco_c_static.lib"
            if dry_run:
                c_api_lib = build_dir / "Release" / "draco_c.lib"
                core_lib = build_dir / "draco" / "Release" / "draco.lib"
            else:
                c_api_lib = find_build_file(build_dir, build_dir / "Release" / "draco_c.lib", "draco_c.lib")
                core_lib = find_build_file(build_dir, build_dir / "draco" / "Release" / "draco.lib", "draco.lib")
            combine_static_libs(c_api_lib, core_lib, output_path, host_os, dry_run=dry_run)
        else:
            raise SystemExit(f"Unsupported host OS: {host_os}")


def verify_artifacts(output_dir: Path, host_os: str, mode: str) -> None:
    artifacts = expected_artifacts(output_dir, host_os, mode)
    missing_or_empty: list[Path] = []
    for path in artifacts:
        if not path.is_file() or path.stat().st_size == 0:
            missing_or_empty.append(path)
    if missing_or_empty:
        formatted = "\n".join(f"  - {path}" for path in missing_or_empty)
        raise SystemExit(f"Missing or empty artifacts:\n{formatted}")
    for path in artifacts:
        print(f"Verified {path} ({path.stat().st_size} bytes)")


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Build Google Draco C API native libraries for odin-draco.")
    parser.add_argument(
        "--mode",
        choices=("all", "shared", "static"),
        default="all",
        help="Build mode to run or verify (default: all).",
    )
    parser.add_argument(
        "--arch",
        default=None,
        help="Target architecture override (x64 or arm64; auto-detected by default).",
    )
    parser.add_argument(
        "--jobs",
        type=int,
        default=os.cpu_count() or 1,
        help="Number of parallel build jobs (default: CPU count).",
    )
    parser.add_argument(
        "--verify-only",
        action="store_true",
        help="Verify expected artifacts exist and are non-empty without building.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print build commands without running them.",
    )
    args = parser.parse_args(argv)
    if args.jobs < 1:
        parser.error("--jobs must be at least 1")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    base_dir = Path(__file__).resolve().parent
    host_os = detect_os()
    arch = detect_arch(host_os, args.arch)
    output_dir = base_dir / f"{host_os}_{arch}"

    if args.verify_only:
        verify_artifacts(output_dir, host_os, args.mode)
        return 0

    ensure_upstream_source(base_dir / "draco", UPSTREAM_REMOTE, UPSTREAM_REVISION, dry_run=args.dry_run)

    modes = ("shared", "static") if args.mode == "all" else (args.mode,)
    for mode in modes:
        build_variant(base_dir, output_dir, host_os, arch, mode, args.jobs, dry_run=args.dry_run)

    if not args.dry_run:
        verify_artifacts(output_dir, host_os, args.mode)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
