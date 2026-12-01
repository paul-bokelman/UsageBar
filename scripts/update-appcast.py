#!/usr/bin/env python3
"""Add a release to appcast.xml, the Sparkle feed UsageBar checks (SUFeedURL in Config/Info.plist).

    scripts/update-appcast.py <version> <dmg> <signature-attrs> <notes.md> [--min-os 26.0]

<signature-attrs> is what Sparkle's sign_update prints for the DMG:
    sparkle:edSignature="..." length="..."
The newest release goes first; re-adding a version replaces its entry.
"""
import argparse
import html
import re
import sys
from email.utils import formatdate
from pathlib import Path

REPO = "https://github.com/paul-bokelman/UsageBar"
APPCAST = Path(__file__).resolve().parent.parent / "appcast.xml"

HEADER = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Sparkle update feed for UsageBar. Written by scripts/release.sh; newest release first. -->
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>UsageBar</title>
    <link>{REPO}</link>
    <description>UsageBar releases</description>
    <language>en</language>
"""
FOOTER = """  </channel>
</rss>
"""


def item(version: str, signature: str, notes: str, min_os: str) -> str:
    url = f"{REPO}/releases/download/v{version}/UsageBar.dmg"
    # CDATA can't contain its own terminator
    notes = notes.replace("]]>", "]]&gt;")
    return f"""    <item>
      <title>Version {html.escape(version)}</title>
      <pubDate>{formatdate(usegmt=True)}</pubDate>
      <link>{REPO}/releases/tag/v{version}</link>
      <sparkle:version>{version}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{min_os}</sparkle:minimumSystemVersion>
      <description sparkle:format="markdown"><![CDATA[
{notes.strip()}
]]></description>
      <enclosure url="{url}" type="application/octet-stream" {signature.strip()}/>
    </item>
"""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("version")
    parser.add_argument("dmg")
    parser.add_argument("signature")
    parser.add_argument("notes")
    parser.add_argument("--min-os", default="26.0")
    args = parser.parse_args()

    if not re.fullmatch(r'sparkle:edSignature="[^"]+" length="\d+"', args.signature.strip()):
        print(f"Unexpected sign_update output: {args.signature!r}", file=sys.stderr)
        return 1

    items = []
    if APPCAST.exists():
        items = re.findall(r"    <item>.*?</item>\n", APPCAST.read_text(), flags=re.S)
        marker = f"<sparkle:version>{args.version}</sparkle:version>"
        items = [i for i in items if marker not in i]

    notes = re.sub(r"<!--.*?-->", "", Path(args.notes).read_text(), flags=re.S)
    new = item(args.version, args.signature, notes, args.min_os)
    APPCAST.write_text(HEADER + new + "".join(items) + FOOTER)
    print(f"appcast.xml: added {args.version} ({len(items) + 1} releases)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
