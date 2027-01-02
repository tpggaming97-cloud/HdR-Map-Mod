"""Packs HdR-Map.zip, the download linked in the README: the addon folder and the program.
Leaves the file alone when its contents are already up to date. usage: python3 tools/pack_zip.py"""
import pathlib, zipfile

root = pathlib.Path(__file__).resolve().parent.parent
out = root / 'HdR-Map.zip'
paths = [p for p in sorted((root / 'HdRMap').rglob('*')) if p.is_file()] + [root / 'HdR Map.exe']
files = {p.relative_to(root).as_posix(): p.read_bytes() for p in paths}

if out.exists():
    with zipfile.ZipFile(out) as z:
        if {n: z.read(n) for n in z.namelist()} == files:
            raise SystemExit(print('HdR-Map.zip is already up to date'))
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name, data in files.items():
        z.writestr(name, data)
print(f'HdR-Map.zip: {len(files)} files, {out.stat().st_size // 1024} KB')
