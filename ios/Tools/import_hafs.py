#!/usr/bin/env python3
"""Import the Tanzil Uthmani Hafs text into a read-only Wasl edition bundle.

The verse text is copied verbatim. Search keys are stored separately and are
never used as display text. Tilawa word indices are mapped onto display tokens
without changing the source code points.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import xml.etree.ElementTree as ET
from pathlib import Path

MARKS = set("ۖۗۘۙۚۛۜ۞۩ۤ")
BASMALA_START = {"بِسْمِ", "بِّسْمِ"}
BASMALA_REST = ["ٱللَّهِ", "ٱلرَّحْمَـٰنِ", "ٱلرَّحِيمِ"]
TANZIL_SHA256 = "aa0bf9278a177a12e6d9bef621ce37a1d24fa35168b5ae9c13ebcbe01e3686cf"
REF_SHA256 = "09d628ac59dde4dd5f2c6cb159a3019f1ac95761c012d2eea347991aadc8ee08"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_text(text: str) -> str:
    return sha256_bytes(text.encode("utf-8"))


def is_marker(token: str) -> bool:
    return bool(token) and all(ch in MARKS for ch in token)


def parse_tanzil(path: Path) -> list[tuple[int, int, str]]:
    raw = path.read_bytes()
    digest = sha256_bytes(raw)
    if digest != TANZIL_SHA256:
        raise SystemExit(f"Tanzil file checksum mismatch: {digest}")
    ayahs: list[tuple[int, int, str]] = []
    for line in raw.decode("utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        surah, ayah, text = line.split("|", 2)
        ayahs.append((int(surah), int(ayah), text))
    if len(ayahs) != 6236:
        raise SystemExit(f"Expected 6236 ayahs, found {len(ayahs)}")
    return ayahs


def parse_metadata(path: Path) -> dict:
    root = ET.parse(path).getroot()
    surahs = []
    for node in root.find("suras"):
        surahs.append(
            {
                "number": int(node.attrib["index"]),
                "ayahCount": int(node.attrib["ayas"]),
                "nameArabic": node.attrib["name"],
                "nameTransliterated": node.attrib["tname"],
                "nameEnglish": node.attrib["ename"],
                "revelation": node.attrib["type"],
            }
        )
    pages = []
    for node in root.find("pages"):
        pages.append(
            {
                "page": int(node.attrib["index"]),
                "surah": int(node.attrib["sura"]),
                "ayah": int(node.attrib["aya"]),
            }
        )
    return {"surahs": surahs, "pages": pages}


def page_for(pages: list[dict], surah: int, ayah: int) -> int | None:
    current = None
    for entry in pages:
        if (entry["surah"], entry["ayah"]) <= (surah, ayah):
            current = entry["page"]
        else:
            break
    return current


def tokenize(text: str) -> list[dict]:
    tokens = []
    utf16 = 0
    parts = text.split(" ")
    for index, part in enumerate(parts):
        if index:
            utf16 += 1  # the separating space, preserved in the original text
        length = len(part.encode("utf-16-le")) // 2
        kind = "marker" if is_marker(part) else "word"
        tokens.append(
            {
                "text": part,
                "kind": kind,
                "utf16Start": utf16,
                "utf16Length": length,
            }
        )
        utf16 += length
    reconstructed = " ".join(token["text"] for token in tokens)
    if reconstructed != text:
        raise SystemExit("Token round-trip failed; refusing to alter verse text")
    return tokens


def lexical_words(surah: int, ayah: int, tokens: list[dict]) -> tuple[list[int], bool]:
    word_indexes = [i for i, token in enumerate(tokens) if token["kind"] == "word"]
    words = [tokens[i]["text"] for i in word_indexes]
    basmala = False
    if not (surah == 1 and ayah == 1) and len(words) >= 4:
        if words[0] in BASMALA_START and words[1:4] == BASMALA_REST:
            word_indexes = word_indexes[4:]
            basmala = True
    return word_indexes, basmala


def search_key(text: str) -> str:
    stripped = []
    for ch in text:
        code = ord(ch)
        if 0x064B <= code <= 0x065F:
            continue
        if code in {0x0640, 0x0670} or 0x06D6 <= code <= 0x06ED:
            continue
        stripped.append(ch)
    return "".join(stripped).replace("ٱ", "ا").replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tanzil", required=True)
    parser.add_argument("--metadata", required=True)
    parser.add_argument("--tilawa-ref", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    tanzil_path = Path(args.tanzil)
    metadata_path = Path(args.metadata)
    ref_path = Path(args.tilawa_ref)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    ayahs = parse_tanzil(tanzil_path)
    metadata = parse_metadata(metadata_path)
    ref_bytes = ref_path.read_bytes()
    if sha256_bytes(ref_bytes) != REF_SHA256:
        raise SystemExit("Tilawa reference checksum mismatch")
    ref = json.loads(ref_bytes)
    packed = ref["packedAyahs"]
    dictionary = ref["dict"]

    records = []
    unmatched = 0
    for (surah, ayah, text), packed_ayah in zip(ayahs, packed):
        if packed_ayah[0] != surah or packed_ayah[1] != ayah:
            raise SystemExit(f"Reference order mismatch at {surah}:{ayah}")
        tokens = tokenize(text)
        word_indexes, basmala = lexical_words(surah, ayah, tokens)
        sdk_ids = packed_ayah[2]
        sdk_words = [dictionary[i][0] for i in sdk_ids]
        mapped = [tokens[i]["text"] for i in word_indexes]
        if mapped != sdk_words:
            raise SystemExit(f"Word map mismatch at {surah}:{ayah}: {mapped} != {sdk_words}")
        sdk_word = 1
        for index in word_indexes:
            tokens[index]["sdkWord"] = sdk_word
            sdk_word += 1
        for token in tokens:
            token.setdefault("sdkWord", None)
            if token["kind"] == "word" and token["sdkWord"] is None:
                unmatched += 1
        records.append(
            {
                "surah": surah,
                "ayah": ayah,
                "text": text,
                "sha256": sha256_text(text),
                "searchKey": search_key(text),
                "page": page_for(metadata["pages"], surah, ayah),
                "basmalaPrefix": basmala,
                "tokens": tokens,
                "sdkWordCount": len(sdk_ids),
            }
        )

    edition = {
        "id": "hafs-tanzil-uthmani-1.1",
        "version": "1.1",
        "riwayah": "hafs",
        "publisher": "Tanzil Project",
        "sourceURL": "https://tanzil.net",
        "downloadURL": "https://tanzil.net/pub/download/index.php",
        "rights": "CC BY 3.0, verbatim copies only. Changing the text is not allowed.",
        "attribution": "Tanzil Quran Text (Uthmani, Version 1.1), Copyright (C) 2007-2021 Tanzil Project, License: Creative Commons Attribution 3.0, https://tanzil.net",
        "checksum": TANZIL_SHA256,
        "verseNumbering": "Kufan / Hafs, 6236 ayahs",
        "font": "System Arabic font pending a verified KFGQPC file from the publisher",
        "reviewerSignOff": None,
        "reviewStatus": "Imported from Tanzil with checksums. Qualified reviewer sign-off is still required before release.",
        "capabilities": {
            "manualPractice": True,
            "voiceTracking": True,
            "referenceAudio": False,
            "pronunciationFeedback": False,
        },
        "tilawaReference": {
            "version": "ref-v6-45",
            "sha256": REF_SHA256,
            "source": "Tanzil Uthmani, as packed by Tilawa v6",
        },
        "unmatchedDisplayWords": unmatched,
        "ayahCount": len(records),
    }

    (out_dir / "hafs-tanzil-uthmani-1.1.json").write_text(
        json.dumps({"edition": edition, "surahs": metadata["surahs"], "ayahs": records}, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    (out_dir / "manifest.json").write_text(json.dumps(edition, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (out_dir / "TANZIL-NOTICE.txt").write_text(
        tanzil_path.read_text(encoding="utf-8").split("# PLEASE DO NOT REMOVE")[-1]
        if "# PLEASE DO NOT REMOVE" in tanzil_path.read_text(encoding="utf-8")
        else tanzil_path.read_text(encoding="utf-8")[-1200:],
        encoding="utf-8",
    )
    # Keep the verbatim source beside the derived bundle.
    (out_dir / "quran-uthmani.txt").write_bytes(tanzil_path.read_bytes())
    print(f"Wrote {len(records)} ayahs, unmatched display words: {unmatched}")


if __name__ == "__main__":
    main()
