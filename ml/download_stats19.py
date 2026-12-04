"""Download the three DfT STATS19 CSVs the training pipeline needs.

Which files and why is documented in `docs/ml-training-data.md`. This script only
fetches them into `data/` (git-ignored); it never touches the repository state.

Usage (from the repository root):

  python ml/download_stats19.py                 # the recommended five-year bundle
  python ml/download_stats19.py --years 2024 2025
  python ml/download_stats19.py --what collision --out data
"""

from __future__ import annotations

import argparse
import sys
import urllib.request
from pathlib import Path

BASE = "https://data.dft.gov.uk/road-accidents-safety-data"
KINDS = ("collision", "vehicle", "casualty")
README = "https://www.gov.uk/government/statistical-data-sets/road-safety-open-data"

# Last five published years in a single file per kind: one download instead of five,
# and every run uses the same codebook revision.
FIVE_YEAR = "last-5-years"


def url_for(kind: str, span: str) -> str:
    return f"{BASE}/dft-road-casualty-statistics-{kind}-{span}.csv"


def download(url: str, target: Path) -> None:
    if target.exists() and target.stat().st_size > 0:
        print(f"skip  {target.name}  ({target.stat().st_size / 1e6:.1f} MB already there)")
        return
    print(f"get   {url}")
    request = urllib.request.Request(url, headers={"User-Agent": "saferoute-training/1.0"})
    with urllib.request.urlopen(request, timeout=180) as response, target.open("wb") as handle:
        total = int(response.headers.get("Content-Length") or 0)
        done = 0
        while chunk := response.read(1 << 20):
            handle.write(chunk)
            done += len(chunk)
            if total:
                print(f"\r      {done / 1e6:6.1f} / {total / 1e6:.1f} MB", end="", flush=True)
    print(f"\nok    {target.name}  {target.stat().st_size / 1e6:.1f} MB")


def main() -> None:
    parser = argparse.ArgumentParser(description="Fetch the STATS19 CSVs used for training")
    parser.add_argument("--years", nargs="*", default=None, help="per-year files, e.g. 2024 2025")
    parser.add_argument("--what", choices=KINDS, action="append", help="only these kinds (repeatable)")
    parser.add_argument("--out", type=Path, default=Path("data"), help="target folder (default: data)")
    args = parser.parse_args()

    kinds = args.what or list(KINDS)
    spans = args.years or [FIVE_YEAR]
    args.out.mkdir(parents=True, exist_ok=True)

    print(f"source: {README}")
    for span in spans:
        for kind in kinds:
            download(url_for(kind, span), args.out / f"dft-road-casualty-statistics-{kind}-{span}.csv")

    print("\nnext:")
    print(
        "  python ml/train_severity.py "
        + " ".join(
            f'--{kind}s data/dft-road-casualty-statistics-{kind}-{spans[0]}.csv' for kind in kinds
        )
    )
    print("  (the loader also accepts a glob or a comma-separated list per kind)")


if __name__ == "__main__":
    sys.exit(main())
