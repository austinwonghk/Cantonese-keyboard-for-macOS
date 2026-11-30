#!/bin/bash
set -euo pipefail
text="${1:-neihou}"
printf 'Testing Google Cantonese with: %s\n' "$text"
/usr/bin/curl --fail --show-error --silent --max-time 15 --request POST --get \
  --data-urlencode "text=$text" --data 'itc=yue-hant-t-i0-und' --data 'num=13' \
  --data 'cp=0' --data 'cs=1' --data 'ie=utf-8' --data 'oe=utf-8' --data 'app=chext' \
  'https://inputtools.google.com/request'
printf '\n'
