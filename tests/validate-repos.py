#!/usr/bin/env python3
"""Validate a generated apt+pacman repo site (dummy 1.2.3 packages)."""
import hashlib
import pathlib
import sys
import tarfile

site = pathlib.Path(sys.argv[1])
repo = site / "pacman/aarch64"
pkg = repo / "omp-1.2.3-1-aarch64.pkg.tar.xz"
assert pkg.exists(), pkg
assert (site / "dists/stable/Release").exists()
with tarfile.open(repo / "omp-termux.db.tar.gz") as db:
    desc = db.extractfile("omp-1.2.3-1/desc").read().decode()
assert "%FILENAME%\nomp-1.2.3-1-aarch64.pkg.tar.xz" in desc, desc
assert "%ISIZE%\n28" in desc and "%ARCH%\naarch64" in desc, desc
sha = hashlib.sha256(pkg.read_bytes()).hexdigest()
assert f"%SHA256SUM%\n{sha}" in desc, desc
assert f"%CSIZE%\n{pkg.stat().st_size}" in desc, desc
with tarfile.open(repo / "omp-termux.files.tar.gz") as db:
    files = db.extractfile("omp-1.2.3-1/files").read().decode()
assert "data/data/com.termux/files/usr/bin/omp" in files, files
print("repos validated")
