import hashlib
import json
import re
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
app = "gemini-niang-usage"
version = json.loads((root / app / "package.json").read_text(encoding="utf-8"))["version"]
if not re.fullmatch(r"\d+\.\d+\.\d+", version):
    raise SystemExit("Expected a stable version")

manifest = json.loads((root / app / "runtime/install-files.json").read_text(encoding="utf-8"))
files = [f"{app}/{item}" for item in manifest]
files += [f"{app}/LICENSE", f"{app}/assets/CHARACTER-NOTICE.txt", f"{app}/assets/quotes-LICENSE.txt"]
files += ["README.md", "LICENSE", f"{app}/CHANGELOG.md", "安装Gemini娘.cmd", "打开Gemini娘.cmd",
          "卸载Gemini娘.cmd", "检查Antigravity额度.cmd"]

dist = root / "dist"
dist.mkdir(exist_ok=True)
archive = dist / f"gemini-niang-usage-widget-v{version}-windows.zip"
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
    for file in sorted(set(files)):
        entry = zipfile.ZipInfo(f"Gemini娘额度挂件/{file}", (2026, 1, 1, 0, 0, 0))
        bundle.writestr(entry, (root / file).read_bytes(), compress_type=zipfile.ZIP_DEFLATED)
with zipfile.ZipFile(archive) as bundle:
    if bundle.testzip() is not None:
        raise SystemExit("Archive integrity check failed")
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(dist / "SHA256SUMS.txt").write_text(f"{digest}  {archive.name}\n", encoding="utf-8")
print(archive)
