"""Render the Arabic project docs to PDF via Chrome's print engine.

Markdown -> HTML (markdown_it, GFM tables) -> headless Chrome --print-to-pdf.

Chrome is used rather than a Python PDF library because Arabic needs shaping and bidi
reordering, and Chrome's text stack does that correctly out of the box. The page is laid
out RTL and the font is the app's own IBM Plex Sans Arabic, so the PDF matches the product.
"""

from __future__ import annotations

import base64
import io
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from markdown_it import MarkdownIt

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "mobile" / "assets" / "fonts"
OUT_DIR = ROOT / "deliverables" / "docs-pdf"

CHROME_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]

DOCS = [
    ("app-overview-ar.md", "SafeRoute - نظرة شاملة على التطبيق"),
    ("model-strengths-ar.md", "SafeRoute - مميزات نموذج تحليل الخطورة"),
    ("project-full-ar.md", "SafeRoute - شرح المشروع كامل"),
]

CSS = """
@page { size: A4; margin: 18mm 16mm 20mm 16mm; }

@font-face { font-family: 'PlexAr'; font-weight: 400; src: url('__F400__') format('truetype'); }
@font-face { font-family: 'PlexAr'; font-weight: 500; src: url('__F500__') format('truetype'); }
@font-face { font-family: 'PlexAr'; font-weight: 600; src: url('__F600__') format('truetype'); }
@font-face { font-family: 'PlexAr'; font-weight: 700; src: url('__F700__') format('truetype'); }

* { box-sizing: border-box; }

html { direction: rtl; }

body {
  font-family: 'PlexAr', 'Segoe UI', sans-serif;
  font-size: 10.5pt;
  line-height: 1.85;
  color: #1B2333;
  margin: 0;
  text-align: right;
}

h1 {
  font-size: 21pt;
  font-weight: 700;
  line-height: 1.45;
  color: #1F3FCB;
  margin: 0 0 4mm 0;
  padding-bottom: 4mm;
  border-bottom: 2.5pt solid #1F3FCB;
  page-break-before: avoid;
}

h2 {
  font-size: 14.5pt;
  font-weight: 700;
  color: #12203F;
  margin: 9mm 0 3mm 0;
  padding-right: 3.5mm;
  border-right: 4pt solid #1F3FCB;
  page-break-after: avoid;
}

h3 {
  font-size: 12pt;
  font-weight: 600;
  color: #26365C;
  margin: 6mm 0 2mm 0;
  page-break-after: avoid;
}

p { margin: 0 0 3mm 0; text-align: justify; }

strong { font-weight: 700; color: #0E1A33; }

ul, ol { margin: 0 0 3.5mm 0; padding-right: 6mm; padding-left: 0; }
li { margin-bottom: 1.6mm; text-align: justify; }

table {
  width: 100%;
  border-collapse: collapse;
  margin: 3mm 0 5mm 0;
  font-size: 9.6pt;
  page-break-inside: avoid;
}

th {
  background: #EFF3FF;
  color: #12203F;
  font-weight: 700;
  padding: 2.2mm 2.5mm;
  border: 0.6pt solid #C8D3EE;
  text-align: right;
}

td {
  padding: 2.2mm 2.5mm;
  border: 0.6pt solid #DDE3F0;
  vertical-align: top;
  text-align: right;
}

tbody tr:nth-child(even) td { background: #FAFBFF; }

/* The first-column width of a `<code>` table is pinned inline by build_html(); these two
   rules only keep the identifier on one line and out of the prose's way. */
.codetable td:first-child { white-space: nowrap; }

blockquote {
  margin: 4mm 0;
  padding: 3mm 4mm;
  background: #F4F7FF;
  border-right: 4pt solid #7C93E8;
  border-radius: 2pt;
  color: #24304F;
  page-break-inside: avoid;
}

blockquote p:last-child { margin-bottom: 0; }

code {
  font-family: 'Consolas', 'Courier New', monospace;
  font-size: 9pt;
  background: #EEF1F7;
  padding: 0.4mm 1.2mm;
  border-radius: 2pt;
  direction: ltr;
  unicode-bidi: embed;
  display: inline-block;
}

hr { border: none; border-top: 0.8pt solid #D8DFEC; margin: 7mm 0; }

h2 + p, h2 + table, h2 + ul, h2 + ol { page-break-before: avoid; }
"""


def mark_code_tables(html: str) -> str:
    """Give tables whose first body cell is a `<code>` identifier a narrow first column.

    `width` on a cell is only a hint to the auto layout algorithm and the print renderer
    ignores small percentages, so the width is pinned with `table-layout: fixed` plus an
    explicit `<colgroup>` - the one form every engine honours.
    """

    def repl(match: re.Match) -> str:
        table = match.group(0)
        first_cell = re.search(r"<tbody>\s*<tr>\s*<td>(.*?)</td>", table, re.S)
        if not (first_cell and first_cell.group(1).strip().startswith("<code>")):
            return table
        return table.replace(
            "<table>",
            '<table class="codetable" style="table-layout:fixed">'
            '<colgroup><col style="width:22%"><col></colgroup>',
            1,
        )

    return re.sub(r"<table>.*?</table>", repl, html, flags=re.S)


NUMBER_CSS = """
@page { size: A4; margin: 0; }
html, body { margin: 0; padding: 0; }
.pg { width: 210mm; height: 297mm; position: relative; page-break-after: always; }
.pg:last-child { page-break-after: auto; }
.pg span {
  position: absolute; left: 0; right: 0; bottom: 9mm;
  text-align: center; font-family: 'PlexAr'; font-size: 8.5pt; color: #8A95A8;
  /* Isolated LTR: without this the RTL paragraph reorders "1 / 9" into "9 / 1". */
  direction: ltr; unicode-bidi: isolate;
}
"""


def add_page_numbers(chrome: str, pdf_path: Path) -> str:
    """Stamp "n / total" at the foot of every page.

    Chrome cannot draw into page margins and there is no PDF drawing library on this machine,
    so the numbers are rendered as a second PDF by the same engine and merged page by page.
    If the overlay does not come out with exactly one page per content page, the numbers are
    skipped rather than risk a misaligned document.
    """
    from pypdf import PdfReader, PdfWriter

    reader = PdfReader(str(pdf_path))
    total = len(reader.pages)

    font = font_url(FONTS / "IBMPlexSansArabic-400.ttf")
    css = NUMBER_CSS.replace("__F__", font)
    css = f"@font-face {{ font-family: 'PlexAr'; src: url('{font}') format('truetype'); }}" + css

    body = "".join(f'<div class="pg"><span>{i} / {total}</span></div>' for i in range(1, total + 1))
    html = f'<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'

    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "numbers.html"
        src.write_text(html, encoding="utf-8")
        overlay_path = Path(tmp) / "numbers.pdf"
        print_pdf(chrome, src, overlay_path)
        overlay = PdfReader(str(overlay_path))

        if len(overlay.pages) != total:
            return f"page numbers skipped (overlay {len(overlay.pages)} vs {total})"

        writer = PdfWriter(clone_from=str(pdf_path))
        for index, page in enumerate(writer.pages):
            page.merge_page(overlay.pages[index])

        stamped = Path(tmp) / "stamped.pdf"
        with stamped.open("wb") as handle:
            writer.write(handle)
        shutil.copyfile(stamped, pdf_path)

    return f"{total} pages numbered"


def font_url(path: Path) -> str:
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:font/ttf;base64,{data}"


def find_chrome() -> str:
    for candidate in CHROME_CANDIDATES:
        if Path(candidate).exists():
            return candidate
    raise SystemExit("Chrome or Edge was not found; cannot print to PDF.")


def build_html(markdown_path: Path, title: str) -> str:
    md = MarkdownIt("commonmark", {"html": False, "linkify": False}).enable("table")
    body = md.render(markdown_path.read_text(encoding="utf-8"))
    body = mark_code_tables(body)

    css = CSS
    for weight in (400, 500, 600, 700):
        css = css.replace(f"__F{weight}__", font_url(FONTS / f"IBMPlexSansArabic-{weight}.ttf"))

    # The source opens with its own `# heading`; the title page supplies it, so drop the
    # duplicate only when it is the first element.
    return (
        "<!doctype html><html dir=\"rtl\" lang=\"ar\"><head><meta charset=\"utf-8\">"
        f"<title>{title}</title><style>{css}</style></head><body>{body}</body></html>"
    )


def print_pdf(chrome: str, html_path: Path, pdf_path: Path) -> None:
    profile = tempfile.mkdtemp(prefix="pdfprof-")
    try:
        subprocess.run(
            [
                chrome,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--no-first-run",
                "--no-default-browser-check",
                "--disable-extensions",
                f"--user-data-dir={profile}",
                "--no-pdf-header-footer",
                "--virtual-time-budget=12000",
                f"--print-to-pdf={pdf_path}",
                html_path.as_uri(),
            ],
            check=True,
            capture_output=True,
            timeout=240,
        )
    finally:
        shutil.rmtree(profile, ignore_errors=True)


def main() -> int:
    chrome = find_chrome()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for name, title in DOCS:
        source = ROOT / "docs" / name
        if not source.exists():
            print(f"skip (missing): {source}")
            continue

        html = build_html(source, title)
        stem = name.replace(".md", "")
        with tempfile.TemporaryDirectory() as tmp:
            html_path = Path(tmp) / f"{stem}.html"
            html_path.write_text(html, encoding="utf-8")
            pdf_path = OUT_DIR / f"{stem}.pdf"
            print_pdf(chrome, html_path, pdf_path)

        size = pdf_path.stat().st_size
        note = add_page_numbers(chrome, pdf_path)
        page_count = len(__import__("pypdf").PdfReader(str(pdf_path)).pages)
        print(f"{pdf_path.name:34s} {page_count:2d} pages  {size/1024:7.1f} KB  {note}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
