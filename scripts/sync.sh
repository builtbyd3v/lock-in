#!/bin/bash
# Copies this checkout to the Mac, which has Xcode.
rsync -a --delete --exclude .git --exclude build --exclude .build "$(dirname "$0")/../" "${1:-mac}:lock-in-build/"
