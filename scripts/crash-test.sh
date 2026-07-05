#!/bin/bash
# Script بسيط لعمل كارثة يدوية على أي كونتينر ومراقبة سلوك الـ Restart Policy
# Usage: ./crash-test.sh <container-name>
CONTAINER=${1:-lab-backend}

echo ">>> الحالة قبل الكرش:"
docker ps --filter "name=$CONTAINER" --format "table {{.Names}}\t{{.Status}}"

echo ">>> بنعمل kill -9 على $CONTAINER ..."
docker kill --signal=SIGKILL "$CONTAINER"

echo ">>> بنراقب سلوك الدوكر كل ثانيتين لمدة 30 ثانية:"
for i in {1..15}; do
    sleep 2
    docker ps --filter "name=$CONTAINER" --format "table {{.Names}}\t{{.Status}}"
done

echo ">>> اللوجز بعد الحدث:"
docker logs --tail 30 "$CONTAINER"
