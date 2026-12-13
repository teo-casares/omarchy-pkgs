#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/proc/acpi/button/lid/LID0" "$scratch/run"
sed -e "s@/sys/bus/@$scratch/sys/bus/@g" -e "s@/proc/acpi/@$scratch/proc/acpi/@g" \
    -e "s@/run/n1x-lid-wake@$scratch/run/n1x-lid-wake@g" n1x-lid-wake > "$scratch/test-hook"
lid="$scratch/proc/acpi/button/lid/LID0/state"
key="$scratch/sys/bus/i2c/devices/i2c-MSHW0794:00/power/wakeup"
touch="$scratch/sys/bus/i2c/devices/i2c-MSHW0734:00/power/wakeup"
button="$scratch/sys/bus/platform/devices/MSHW0040:00/power/wakeup"
for path in "$key" "$touch" "$button"; do mkdir -p "${path%/*}"; done
run() (
  # The sourced hook calls this stub instead of writing to the system journal.
  # shellcheck disable=SC2329
  logger() { :; }
  export INVOCATION_ID=$2
  # shellcheck disable=SC1091
  source "$scratch/test-hook" "$1" suspend
)
for x in enabled disabled; do
  for y in enabled disabled; do
    for z in enabled disabled; do
      echo "$x" > "$key"; echo "$y" > "$touch"; echo "$z" > "$button"
      echo 'state: open' > "$lid"; run pre open
      [[ $(<"$key") == "$x" && $(<"$touch") == "$y" && $(<"$button") == "$z" ]]
      run post open
      echo 'state: closed' > "$lid"; run pre closed; run pre closed; run post stale
      [[ $(<"$key") == disabled && $(<"$touch") == disabled && $(<"$button") == disabled ]]
      echo 'state: open' > "$lid"; run post closed
      [[ $(<"$key") == "$x" && $(<"$touch") == "$y" && $(<"$button") == "$z" ]]
    done
  done
done
rm "$lid"
echo enabled > "$button"; run pre unknown
[[ $(<"$button") == enabled ]]
echo 'state: closed' > "$lid"; run pre ''
[[ $(<"$button") == enabled ]]
rm "$button"; echo enabled > "$key"; run pre removed
[[ ! -e $button && $(<"$key") == disabled ]]
run post removed
[[ ! -e $button && $(<"$key") == enabled ]]
echo 'All 8 initial combinations, repeated pre, stale post, missing lid, no invocation and missing device passed.'
