#!/bin/bash
# アプリに入れなくてよいもの（試作ページなど）を、写したあとの置き場所から消す
set -e
cd "$1"
rm -rf lab logo.html logo_a.html audio/README.md
echo "trimmed: $(du -sh . | cut -f1)"
