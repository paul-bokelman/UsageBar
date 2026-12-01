"""Point a volume's Finder background at its .background image with a real macOS bookmark.

    set-background-bookmark.py <mounted-volume>

dmgbuild synthesizes the bookmark ("pBBk") itself; Finder on macOS 26 ignores that one and shows
a plain window. A bookmark made by Foundation on the mounted volume works, so this asks Swift for
one and stores it in the volume's .DS_Store. Run with the dmgbuild venv's Python.
"""

import glob
import os
import subprocess
import sys
import tempfile

from ds_store import DSStore
from mac_alias import Bookmark

SWIFT = """
import Foundation
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
"""

volume = sys.argv[1]
images = glob.glob(os.path.join(volume, ".background.*"))
if len(images) != 1:
    sys.exit(f"Expected one .background image on {volume}, found {images}")

with tempfile.TemporaryDirectory() as tmp:
    out = os.path.join(tmp, "bookmark")
    subprocess.run(["swift", "-", images[0], out], input=SWIFT, text=True, check=True)
    with open(out, "rb") as f:
        bookmark = Bookmark.from_bytes(f.read())

with DSStore.open(os.path.join(volume, ".DS_Store"), "r+") as store:
    store["."]["pBBk"] = bookmark
