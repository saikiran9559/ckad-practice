#!/usr/bin/env bash
# Scenario 04 solution.
# Diagnosis path you would walk in the exam:
#   kubectl top pods -n observe
#     -> three rows; one (a stress-b pod) shows hundreds of millicores,
#        the sleepers show ~0-1m. Metrics can lag ~30s after pod start;
#        if a row is missing, wait and rerun.
#   kubectl top node
#     -> per-node CPU/memory; the NAME column is what the task wants.
# Traps:
#   - the task wants the POD name (stress-b-<hash>-<hash>), not the
#     deployment name; --no-headers + awk '{print $1}' extracts it.
#   - sort by the CPU column numerically: sort -k2 -nr parses the
#     leading digits of values like '999m' correctly here because every
#     row uses the same milli unit.
#   - write ONLY the name: a trailing full row in the file fails exams
#     that grade file content exactly.
set -euo pipefail

kubectl top pods -n observe --no-headers | sort -k2 -nr | head -1 | awk '{print $1}' > /root/top-cpu-pod.txt
echo "top CPU pod: $(cat /root/top-cpu-pod.txt)"

kubectl top node --no-headers | sort -k2 -nr | head -1 | awk '{print $1}' > /root/top-node.txt
echo "top node: $(cat /root/top-node.txt)"

echo "done; run: bash lab.sh verify"
