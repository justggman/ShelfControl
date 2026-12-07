"""Hand release of Shelf Control: the parts tools\\release.ps1 needs that PowerShell 5.1 does badly.

  pack    builds ShelfControl-<tag>-forever.zip, release.json and changelog.md from the files of a git ref (the tag),
          the way the BigWigsMods packager does: the .toc, CHANGELOG.md, LICENSE, README.md and the .lua
          files the .toc lists, in a folder ShelfControl/, text files with Windows line endings,
          @project-version@ replaced by the tag. Reads git objects, not the working tree.
  compare checks two packages hold the same files with the same bytes (a hand build against the
          packager's, for a test).
  upload  sends the zip to CurseForge (upload-file API). The token is the Windows user variable
          CF_API_KEY (process environment first, then HKCU\\Environment); it is never printed.

Prints one JSON line with the result; exit code 0 on success.
"""
import argparse
import json
import os
import subprocess
import sys
import uuid
import zipfile

ADDON = "ShelfControl"
EXTRA = ["CHANGELOG.md", "LICENSE", "README.md"]
CRLF_EXT = (".lua", ".toc", ".md", ".xml", ".txt")
UPLOAD_URL = "https://wow.curseforge.com/api/projects/{project}/upload-file"


def git_bytes(proj, ref, path):
    r = subprocess.run(["git", "-C", proj, "show", f"{ref}:{path}"], capture_output=True)
    if r.returncode != 0:
        raise SystemExit(out({"ok": False, "error": f"git show {ref}:{path} failed"}, 1))
    return r.stdout


def out(obj, code=0):
    print(json.dumps(obj, ensure_ascii=True))
    return code


def package_files(proj, ref):
    toc = git_bytes(proj, ref, f"{ADDON}.toc").decode("utf-8")
    lua = []
    for line in toc.splitlines():
        s = line.strip()
        if s and not s.startswith("#") and s.lower().endswith(".lua"):
            lua.append(s.replace("\\", "/"))
    return [f"{ADDON}.toc"] + EXTRA + lua


def cmd_pack(a):
    files = package_files(a.proj, a.ref or a.tag)
    os.makedirs(a.out, exist_ok=True)
    name = f"{ADDON}-{a.tag}-forever.zip"
    zpath = os.path.join(a.out, name)
    dirs = []
    for f in files:
        parts = f.split("/")[:-1]
        for i in range(1, len(parts) + 1):
            d = "/".join(parts[:i])
            if d not in dirs:
                dirs.append(d)
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(zipfile.ZipInfo(f"{ADDON}/"), b"")
        for d in dirs:
            z.writestr(zipfile.ZipInfo(f"{ADDON}/{d}/"), b"")
        for f in files:
            data = git_bytes(a.proj, a.ref or a.tag, f)
            if f.lower().endswith(CRLF_EXT):
                data = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            if f.endswith(".toc"):
                if b"@project-version@" not in data:
                    return out({"ok": False, "error": "no @project-version@ in the .toc"}, 1)
                data = data.replace(b"@project-version@", a.tag.encode())
            z.writestr(f"{ADDON}/{f}", data, zipfile.ZIP_DEFLATED)
    meta = {"releases": [{"name": "Shelf Control", "version": a.tag, "filename": name, "nolib": False,
                          "metadata": [{"flavor": "forever", "interface": 16001}]}]}
    jpath = os.path.join(a.out, "release.json")
    with open(jpath, "w", encoding="utf-8", newline="") as fh:
        fh.write(json.dumps(meta, separators=(",", ":")) + "\n")
    # The changelog of the tag, for the CurseForge upload (the working tree may have moved on).
    cpath = os.path.join(a.out, "changelog.md")
    with open(cpath, "wb") as fh:
        fh.write(git_bytes(a.proj, a.ref or a.tag, "CHANGELOG.md"))
    return out({"ok": True, "zip": zpath, "json": jpath, "changelog": cpath, "files": len(files)})


def zip_map(path):
    with zipfile.ZipFile(path) as z:
        return {i.filename: z.read(i) for i in z.infolist() if not i.filename.endswith("/")}


def cmd_compare(a):
    x, y = zip_map(a.a), zip_map(a.b)
    only_a = sorted(set(x) - set(y))
    only_b = sorted(set(y) - set(x))
    differ = sorted(k for k in set(x) & set(y) if x[k] != y[k])
    ok = not (only_a or only_b or differ)
    return out({"ok": ok, "files": len(x), "only_a": only_a, "only_b": only_b, "differ": differ}, 0 if ok else 1)


def token():
    t = os.environ.get("CF_API_KEY")
    if t:
        return t
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
            return winreg.QueryValueEx(k, "CF_API_KEY")[0]
    except OSError:
        return None


def cmd_upload(a):
    with open(a.changelog, encoding="utf-8") as fh:
        changelog = fh.read()
    meta = {"changelog": changelog, "changelogType": "markdown", "displayName": a.display_name,
            "gameVersions": [a.game_version], "releaseType": "release"}
    tok = token()
    if a.dry_run:
        return out({"ok": True, "dry_run": True, "url": UPLOAD_URL.format(project=a.project),
                    "zip": a.zip, "zip_bytes": os.path.getsize(a.zip), "token_present": bool(tok),
                    "metadata": {k: v for k, v in meta.items() if k != "changelog"},
                    "changelog_chars": len(changelog)})
    if not tok:
        return out({"ok": False, "error": "CF_API_KEY is not set"}, 1)
    import urllib.error
    import urllib.request
    boundary = uuid.uuid4().hex
    with open(a.zip, "rb") as fh:
        blob = fh.read()
    body = b"".join([
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"metadata\"\r\n"
        f"Content-Type: application/json\r\n\r\n".encode(), json.dumps(meta).encode("utf-8"), b"\r\n",
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{os.path.basename(a.zip)}\"\r\n"
        f"Content-Type: application/zip\r\n\r\n".encode(), blob, b"\r\n",
        f"--{boundary}--\r\n".encode(),
    ])
    req = urllib.request.Request(UPLOAD_URL.format(project=a.project), data=body, method="POST", headers={
        "X-Api-Token": tok, "Content-Type": f"multipart/form-data; boundary={boundary}",
        "User-Agent": "ShelfControl-release"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            resp = json.loads(r.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as e:
        text = e.read().decode("utf-8", "replace")[:500].replace(tok, "***")
        return out({"ok": False, "status": e.code, "error": text}, 1)
    except (urllib.error.URLError, TimeoutError) as e:
        return out({"ok": False, "error": str(e).replace(tok, "***")}, 1)
    return out({"ok": True, "file_id": resp.get("id")})


def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("pack")
    s.add_argument("--proj", required=True)
    s.add_argument("--tag", required=True)
    s.add_argument("--ref", help="git ref to read the files from (default: the tag)")
    s.add_argument("--out", required=True)
    s = sub.add_parser("compare")
    s.add_argument("a")
    s.add_argument("b")
    s = sub.add_parser("upload")
    s.add_argument("--zip", required=True)
    s.add_argument("--changelog", required=True)
    s.add_argument("--display-name", required=True)
    s.add_argument("--project", type=int, default=1856296)
    s.add_argument("--game-version", type=int, default=17053)
    s.add_argument("--dry-run", action="store_true")
    a = p.parse_args()
    return {"pack": cmd_pack, "compare": cmd_compare, "upload": cmd_upload}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
