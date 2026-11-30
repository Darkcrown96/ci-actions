#!/usr/bin/env python3
import json
import os


def enabled(env_name: str) -> bool:
    return os.environ.get(env_name, "false").strip().lower() == "true"


targets = []
if enabled("OS_MACOS_ARM64"):
    targets.append({
        "name": "macos-arm64",
        "os": "macos-14",
        "goos": "darwin",
        "goarch": "arm64",
        "rust_target": "aarch64-apple-darwin",
        "ext": "",
    })
if enabled("OS_MACOS_X64"):
    targets.append({
        "name": "macos-x64",
        "os": "macos-15-intel",
        "goos": "darwin",
        "goarch": "amd64",
        "rust_target": "x86_64-apple-darwin",
        "ext": "",
    })
if enabled("OS_WINDOWS_X64"):
    targets.append({
        "name": "windows-x64",
        "os": "windows-latest",
        "goos": "windows",
        "goarch": "amd64",
        "rust_target": "x86_64-pc-windows-msvc",
        "ext": ".exe",
    })
if enabled("OS_LINUX_X64"):
    targets.append({
        "name": "linux-x64",
        "os": "ubuntu-latest",
        "goos": "linux",
        "goarch": "amd64",
        "rust_target": "x86_64-unknown-linux-gnu",
        "ext": "",
    })

out_path = os.environ["GITHUB_OUTPUT"]
with open(out_path, "a", encoding="utf-8") as f:
    f.write(f"matrix={json.dumps({'include': targets})}\n")
    f.write(f"has_targets={'true' if targets else 'false'}\n")
