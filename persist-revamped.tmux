#!/bin/sh

persist_revamped_dir=$(cd "$(dirname "$0")" && pwd)
"${persist_revamped_dir}/bin/persist-revamped" apply
