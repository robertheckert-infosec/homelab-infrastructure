#!/bin/bash
# Triggered by Readarr after a book is imported
# Scans the Audiobookshelf audiobooks library
# Requires ABS_TOKEN and ABS_LIBRARY_ID environment variables (set in Readarr container env)
curl -s -X POST \
  -H "Authorization: Bearer ${ABS_TOKEN}" \
  "http://audiobookshelf:80/api/libraries/${ABS_LIBRARY_ID}/scan"
