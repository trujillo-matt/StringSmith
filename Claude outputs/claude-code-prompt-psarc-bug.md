# Bug: PSARC writer corrupts the TOC header — confirmed root cause of the Rocksmith 2014 freeze and the Pipeline test failures

This is no longer a hypothesis. I ran `scripts/inspect-psarc.py` (on branch `claude/sharp-newton-w8ia1o`) against a real StringSmith-built package (`maTheRuFunny_m.psarc`, built from "The Runarounds — Funny How The Universe Works," 5,239,046 bytes) sitting in the live Rocksmith 2014 DLC folder, and it fails to even parse:

```
FATAL: ToCEntryCount is 4050182172, which does not fit in a signed 32-bit integer. The header is corrupt; a reader that allocates a list of this size throws 'Non-negative number required. (Parameter capacity)'
```

A raw hex dump of the first 32 bytes confirms it's not a subtly-wrong number, it's byte-level corruption:

```
00000000: 5053 4152 f168 f168 7a6c 6962 f168 e01c  PSAR.h.hzlib.h..
00000010: f168 e01c f168 e01c f168 e01c 9009 9720  .h...h...h.....
```

`PSAR` (magic) and `zlib` (compression method) landed correctly, but the version field and every numeric header field around them (TOC length, TOC entry size, TOC entry count, block size) got overwritten with a repeating two-byte pattern, `f1 68`. That's a stamped/repeated pattern where structured fields should be, not a miscalculation. Point that at a writer-side bug: something is writing to the wrong offset, writing twice, or racing on a shared buffer/stream position while the header is being finalized.

This is the same failure signature already found independently in the Pipeline test suite: `System.ArgumentOutOfRangeException: Non-negative number required. (Parameter 'capacity')` in `Rocksmith2014.PSARC.Utils.readToC`, on the "PC package carries the PC paths and nothing Mac" and "Mac package carries the Mac paths and nothing PC" tests. That test suite was also seeing `IOException: ... being used by another process` on immediate read-back of a just-written PSARC. Treat these as the same bug, not three separate ones: something in the PSARC write path is not fully flushed/closed before something else (a verifier, a second write pass, a reopen for the other platform's variant) touches the file, and the header that lands on disk is garbage some fraction of the time.

This also explains the real-world symptom directly: when Rocksmith 2014 enumerates DLC and hits this file, its own PSARC reader would try to allocate a list sized by that garbage `ToCEntryCount` (4+ billion), which is consistent with a hang/freeze rather than a clean error, and consistent with the song silently never appearing (the enumerator likely aborts or skips past the entry that made it choke).

## What I need

1. Find the actual write path for PSARC output in the StringSmith writer code (not the `external/` submodule — that's pinned, do not touch it) and identify where the TOC header gets serialized relative to any concurrent access to the same file handle or buffer.
2. Look specifically for: a shared byte buffer or stream reused across the PC/Mac write passes without being reset; a file handle not fully closed/disposed before something reopens it; any async/parallel write of PC and Mac variants that could interleave header writes.
3. Reproduce it deterministically if you can, ideally with a unit test that builds a package and immediately re-reads its own header, since that's exactly what already fails in the Pipeline suite.
4. Explain the actual mechanism before proposing a fix. Don't patch the symptom (e.g. don't just clamp `ToCEntryCount` to a valid range on read) without first showing why the writer produces `f1 68 f1 68` in that region.

## Notes

I have the full raw output of both inspector runs (whole-folder run and isolated run on this package) if you need to see it — ask and I'll paste it. Don't rebuild or touch the live DLC file at `~/Desktop/rs-dlc-evidence/maTheRuFunny_m.psarc` (evidence copy, read-only for this investigation) or the original in the game's DLC folder.
