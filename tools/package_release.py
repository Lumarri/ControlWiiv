"""Assemble the locally built Android/Windows release without bundling sources."""
from pathlib import Path
import hashlib
import shutil
import zipfile

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
apk = root / "build/app/outputs/flutter-apk/app-release.apk"
exe = dist / "ControlWiiv-Receptor.exe"
if not apk.is_file() or not exe.is_file():
    raise SystemExit("Build the APK and receiver executable first")
shutil.copy2(apk, dist / "ControlWiiv.apk")
bundle = dist / "ControlWiiv"
bundle.mkdir(exist_ok=True)
guide = root / "docs/GUIA.md"
if not guide.is_file():
    guide = root / "README.md"
for source, destination in [(dist / "ControlWiiv.apk", "ControlWiiv.apk"),
                            (exe, exe.name), (guide, "LEEME.md")]:
    shutil.copy2(source, bundle / destination)
(bundle / "LEEME.md").write_text(
    guide.read_text(encoding="utf-8")
        .replace("`dist/ControlWiiv.apk`", "`ControlWiiv.apk`")
        .replace("(../README.md)", "(https://github.com/Lumarri/ControlWiiv)"),
    encoding="utf-8")
for name in ["Iniciar-Receptor.cmd", "Conectar-USB.cmd", "Permitir-Hotspot.cmd"]:
    shutil.copy2(root / name, bundle / name)
(bundle / "scripts").mkdir(exist_ok=True)
for source in (root / "scripts").glob("*.ps1"):
    shutil.copy2(source, bundle / "scripts" / source.name)
hashes = []
for path in sorted(bundle.rglob("*")):
    if path.is_file() and path.name != "SHA256SUMS.txt":
        hashes.append(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.relative_to(bundle).as_posix()}")
(bundle / "SHA256SUMS.txt").write_text("\n".join(hashes) + "\n", encoding="utf-8")
archive = dist / "ControlWiiv-1.0.0.zip"
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as output:
    for path in sorted(bundle.rglob("*")):
        if path.is_file():
            output.write(path, path.relative_to(dist))
print(f"Ready: {archive} ({archive.stat().st_size / 1024 / 1024:.1f} MB)")
public_files = [dist / "ControlWiiv.apk", exe, archive]
(dist / "SHA256SUMS.txt").write_text("".join(
    f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n"
    for path in public_files), encoding="utf-8")
