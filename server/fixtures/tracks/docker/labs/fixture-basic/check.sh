#!/bin/sh
# Passes once /lab/solved exists. Writes to stderr so the log is visible.
echo "check ran in $(pwd)" >&2
echo '{"id":"has-hello","title":"hello.txt is there","pass":true}'
if [ -f solved ]; then
  echo '{"id":"solved","title":"solved exists","pass":true}'
else
  echo '{"id":"solved","title":"solved exists","pass":false,"message":"create /lab/solved","file":"solved","line":1}'
fi
