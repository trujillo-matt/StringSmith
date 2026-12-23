#!/bin/bash
export PATH="$HOME/.dotnet:$PATH"
cd /Users/matt.truj/Desktop/StringSmith || exit 1
for s in App Audio Conversion GuitarPro Sync Pipeline; do
  t="tests/StringSmith.$s.Tests/bin/Release/net10.0/StringSmith.$s.Tests.dll"
  echo "=== $s ==="
  START=$(date +%s)
  dotnet "$t" --colours 0 --summary
  CODE=$?
  END=$(date +%s)
  echo "EXIT_CODE=$CODE ELAPSED=$((END-START))s"
done
