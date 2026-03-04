#!/bin/bash
# Move completed audiobooks and trigger Audiobookshelf rescan
# Runs inside the qBittorrent container via AutoRun on torrent completion
# Args: %F = content path, %L = category label

CONTENT_PATH="$1"
CATEGORY="$2"

ABS_URL="http://audiobookshelf:80"
ABS_LIBRARY_ID="c9467bd3-6cf6-471c-b0c1-2a5a4fc57700"
ABS_TOKEN="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VySWQiOiI0OWYyZGE3Yy04ZjA3LTQ5ZjQtOWU1OS03MDBmYTIwNGI0MGQiLCJ1c2VybmFtZSI6InJoZWNrZXJ0IiwiaWF0IjoxNzY0MTEwOTk0fQ.mFZJLDke9vGfezmGv_uRjqj21PwzQM23tv2rRhudTDk"
LOG="/scripts/audiobook.log"

echo "$(date): Script triggered for: $CONTENT_PATH, Category: $CATEGORY" >> "$LOG"

# Case-insensitive match for "audiobooks" category
if [[ "${CATEGORY,,}" == "audiobooks" ]]; then
    BASENAME=$(basename "$CONTENT_PATH")

    echo "$(date): Moving $BASENAME to /audiobooks" >> "$LOG"
    mv "$CONTENT_PATH" "/audiobooks/"

    if [ $? -eq 0 ]; then
        echo "$(date): Move complete" >> "$LOG"

        # Trigger Audiobookshelf library scan
        HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST \
            "${ABS_URL}/api/libraries/${ABS_LIBRARY_ID}/scan" \
            -H "Authorization: Bearer ${ABS_TOKEN}")

        if [ "$HTTP_STATUS" == "200" ]; then
            echo "$(date): Audiobookshelf scan triggered (HTTP $HTTP_STATUS)" >> "$LOG"
        else
            echo "$(date): Audiobookshelf scan FAILED (HTTP $HTTP_STATUS)" >> "$LOG"
        fi
    else
        echo "$(date): Move FAILED for $BASENAME" >> "$LOG"
    fi
fi
