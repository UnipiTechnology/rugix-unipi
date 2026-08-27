#!/bin/bash

set -euo pipefail

if update-alternatives --get-selections  | grep -q -Pe '^regulatory.db\s+auto\s+'; then
	update-alternatives --set-selections <<< "regulatory.db manual /lib/firmware/regulatory.db-upstream"
fi
