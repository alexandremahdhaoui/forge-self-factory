# Copyright 2026 Alexandre Mahdhaoui
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -eu

expected=$1

read_or() { cat "$1" 2>/dev/null || echo "$2"; }
echo "kernel: $(uname -r)"
echo "AppArmor profile: $(read_or /proc/self/attr/current none)"
echo "restriction of user namespaces: $(read_or /proc/sys/kernel/apparmor_restrict_unprivileged_userns none)"
bwrap --version

start_the_sandbox() {
  bwrap --unshare-all --die-with-parent --new-session --clearenv \
    --ro-bind / / --dev /dev --proc /proc \
    --tmpfs /home --tmpfs /root --tmpfs /mnt --tmpfs /run --tmpfs /tmp \
    --ro-bind "$(command -v sh)" /run/runner \
    --remount-ro /home --remount-ro /root --remount-ro /mnt --remount-ro /run --remount-ro /dev \
    --chdir /tmp /run/runner -euc '
      refuse() { echo "the sandbox is open: $*"; exit 3; }
      for hidden in /home /root /mnt; do
        [ -z "$(ls -A "$hidden")" ] || refuse "$hidden holds a file"
      done
      [ "$(tail -n +3 /proc/net/dev | cut -d: -f1 | tr -d " ")" = lo ] || refuse "the network is in reach"
      ! touch /usr/written 2>/dev/null || refuse "/usr is writable"
      ! touch /home/written 2>/dev/null || refuse "/home is writable"
      [ ! -S /var/run/docker.sock ] || refuse "the socket of Docker is in reach"
      [ "$(ls -d /proc/[0-9]* | wc -l)" -lt 8 ] || refuse "the processes of the container are in reach"
      touch /tmp/written
    '
}

code=0
start_the_sandbox || code=$?
case $code in
  0) result=works ;;
  3) result=open ;;
  *) result=blocked ;;
esac

echo "bubblewrap: $result, expected: $expected"
[ "$result" = "$expected" ]
