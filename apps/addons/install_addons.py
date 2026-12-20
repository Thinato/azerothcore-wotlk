#!/usr/bin/env python3
"""Install this repo's WoW AddOns into the 3.3.5a client.

Every folder next to this script that contains a <folder>.toc is an AddOn. Each one is copied to
<client>/Interface/AddOns/<folder>, replacing any older copy completely (files removed from the repo do
not linger in the client). Python 3 stdlib only. See README.md in this folder.
"""

import argparse
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
IGNORE = shutil.ignore_patterns("__pycache__", "*.pyc", ".*", "tools", "tests")


def find_addons(root):
    for name in sorted(os.listdir(root)):
        path = os.path.join(root, name)
        if os.path.isdir(path) and os.path.isfile(os.path.join(path, name + ".toc")):
            yield name, path


def find_child(parent, name):
    """Return parent/name, matching an existing entry case-insensitively (the client runs under Wine)."""
    if os.path.isdir(parent):
        for entry in os.listdir(parent):
            if entry.lower() == name.lower():
                return os.path.join(parent, entry)
    return os.path.join(parent, name)


def main():
    home = os.path.expanduser("~")
    p = argparse.ArgumentParser(description="Copy the AddOns in apps/addons into the client's Interface/AddOns.")
    p.add_argument("--client", default=os.path.join(home, "Games", "ebonhold", "drive_c", "WoW",
                                                    "ChromieCraft_3.3.5a"),
                   help="client root (contains Data/ and Interface/)")
    p.add_argument("--dry-run", action="store_true", help="only print what would be installed")
    p.add_argument("names", nargs="*", help="install only these AddOns (default: all)")
    args = p.parse_args()

    if not os.path.isdir(os.path.join(args.client, "Data")):
        raise SystemExit(f"client not found (no Data/ folder): {args.client}")

    addons = list(find_addons(HERE))
    if args.names:
        known = {name for name, _ in addons}
        missing = [n for n in args.names if n not in known]
        if missing:
            raise SystemExit(f"unknown AddOn(s): {', '.join(missing)}; found: {', '.join(sorted(known))}")
        addons = [(n, path) for n, path in addons if n in args.names]
    if not addons:
        raise SystemExit(f"no AddOns (folders with a matching .toc) in {HERE}")

    dest_root = find_child(find_child(args.client, "Interface"), "AddOns")
    print(f"Installing into {dest_root}")
    for name, src in addons:
        target = os.path.join(dest_root, name)
        files = sum(len(fs) for _, _, fs in os.walk(src))
        if args.dry_run:
            print(f"  would install {name} ({files} files)")
            continue
        os.makedirs(dest_root, exist_ok=True)
        replaced = os.path.exists(target)
        if replaced:
            shutil.rmtree(target)
        shutil.copytree(src, target, ignore=IGNORE)
        copied = sum(len(fs) for _, _, fs in os.walk(target))
        print(f"  {'replaced' if replaced else 'installed'} {name} -> {target} ({copied} files)")
    if not args.dry_run:
        print("Done. Reload the UI (/reload) or restart the client to load the changes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
