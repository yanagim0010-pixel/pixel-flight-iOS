#!/bin/bash
# 写真の小さな控えを、実行記録（ログ）にも残す：shots/*.png → 横360のJPEGを文字にして出力
for f in shots/*.png; do
  if command -v sips >/dev/null; then sips -Z 760 -s format jpeg -s formatOptions 60 "$f" --out /tmp/t.jpg >/dev/null 2>&1
  else python3 -c "import PIL" 2>/dev/null || python3 -m pip install -q --break-system-packages pillow; python3 -c "from PIL import Image;import sys;i=Image.open(sys.argv[1]).convert('RGB');i.thumbnail((760,760));i.save('/tmp/t.jpg',quality=60)" "$f"; fi
  echo "=====SHOT $(basename "$f")"; base64 < /tmp/t.jpg | tr -d '\n' | fold -w 4000; echo; echo "=====END"
done
for f in shots/*.txt; do echo "=====TEXT $(basename "$f")"; tail -60 "$f"; done
