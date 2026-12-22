import csv
import os
import wave

XUN = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MANIFEST = os.path.join(XUN, "data", "numbers", "audio_manifest.csv")
HEADER = ["id", "kind", "file", "title", "loop", "duration_sec", "source", "license", "attribution", "used_in", "notes"]
KINDS = {"bgm", "ambient", "sfx_battle", "sfx_ui", "voice"}


def main():
    passed = 0
    failed = 0
    seen = set()
    with open(MANIFEST, "r", encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader, None)
        if header != HEADER:
            print("HEADER MISMATCH: %r" % (header,))
            print("AUDIO CHECK pass=0 fail=1")
            return
        for line_no, row in enumerate(reader, start=2):
            errs = []
            if len(row) != len(HEADER):
                errs.append("columns=%d" % len(row))
                failed += 1
                print("FAIL line=%d %s" % (line_no, "; ".join(errs)))
                continue
            ident, kind, rel, title, loop, duration, source, license_, attribution, used_in, notes = row
            if ident in seen:
                errs.append("duplicate_id=%s" % ident)
            seen.add(ident)
            if kind not in KINDS:
                errs.append("bad_kind=%s" % kind)
            path = os.path.join(XUN, rel.replace("/", os.sep))
            if not os.path.isfile(path):
                errs.append("missing_file=%s" % rel)
            else:
                try:
                    with wave.open(path, "rb") as w:
                        frames = w.getnframes()
                        rate = w.getframerate()
                        actual = frames / float(rate) if rate else 0.0
                    stated = float(duration)
                    if stated <= 0.0:
                        errs.append("duration<=0")
                    if actual <= 0.0:
                        errs.append("wav_no_frames")
                    if abs(actual - stated) > 0.05:
                        errs.append("duration_mismatch=%.3f/%.3f" % (actual, stated))
                except Exception as exc:
                    errs.append("wav_read_error=%s" % exc)
            if loop not in ("0", "1"):
                errs.append("bad_loop=%s" % loop)
            for name, value in (("source", source), ("license", license_), ("attribution", attribution), ("used_in", used_in), ("title", title)):
                if not value.strip():
                    errs.append("empty_%s" % name)
            if errs:
                failed += 1
                print("FAIL id=%s %s" % (ident, "; ".join(errs)))
            else:
                passed += 1
    print("AUDIO CHECK pass=%d fail=%d" % (passed, failed))


if __name__ == "__main__":
    main()
