#!/bin/bash
mkdir -p shots/walk
(until [ -f done ]; do
   if adb shell pidof edu.gulmohar.campus > /dev/null 2>&1; then
     adb exec-out screencap -p > "shots/walk/$(date +%s).png"
   fi
   sleep 4
 done) &
(while [ ! -f done ]; do free -m | awk '/Mem/ {print "MEMORY used " $3 " free " $7}'; sleep 20; done) &
bash .github/scripts/use_on_android.sh || true
touch done; sleep 5
