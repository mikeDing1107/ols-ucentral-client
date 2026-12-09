#!/bin/bash

pipe="/var/lib/ucentral/upgrade_pipe"
logs_f="/var/lib/ucentral/logs"

# Keep a single daemon instance. ucentral-client.sh wait() spawns one via
# systemd-run on every service (re)start; without this guard the old
# instances accumulate and multiple readers race on the same FIFO during
# a partial upgrade. Extra instances exit immediately.
exec 9>/var/lib/ucentral/partialupdate.lock
flock -n 9 || exit 0

function upgrade()
{
  local file="$1"

  if file $file | grep "Debian binary package" >/dev/null 2>&1 ; then
    echo "Trying to install '$file' deb..."
    # Give ucentral app at least some time to flush logs / upgrade state etc
    # The problem is there's no other way to secure upgrade state report
    # to GW, since this pipe is 'one-way-only' mechanism (to simplify implementation).
    # Without this sleep, ucentral app might not even be able to report upgrade state,
    # as internally it uses polling mechanism (every 1 sec), and running this script
    # kills ucentral-docker immediately.
    # More elegant solution / WA TBD.
    #
    # TBD: verify integrity of package itself, report fails back to the app
    # to prevent situations where client's been removed, but the package itself
    # is broken and thus connection to GW's been lost.
    sleep 5
      sudo dpkg -r ucentral-client &&
      sudo dpkg -i $file &&
      rm -f $file &&
      sudo reboot && exit 0
  else
    echo "Invalid '$file' file received for partial (deb) upgrade!"
  fi

}

function upgrade_img()
{
  local file="$1"

  # Reset previous result marker (stale SUCCESS/FAIL from an earlier attempt)
  rm -f /var/lib/ucentral/img_upgrade_result

  if [ ! -f "$file" ]; then
    echo "FAIL:image file not found: $file" > /var/lib/ucentral/img_upgrade_result
    echo "Full image file '$file' not found"
    return
  fi

  echo "Trying to install full image '$file'..."
  # Give ucentral app time to flush upgrade state to GW (see upgrade())
  sleep 5

  if sudo sonic-installer install -y "$file"; then
    rm -f "$file"
    echo "SUCCESS" > /var/lib/ucentral/img_upgrade_result
    echo "Full image installed successfully"
  else
    echo "FAIL:sonic-installer install failed" > /var/lib/ucentral/img_upgrade_result
    echo "Full image install FAILED"
  fi
}

function handle_pipe_cmd()
{
  case $1 in
    exit)
      echo "exit cmd received...now exiting"
      exit
    ;;
    upgrade)
      echo "'upgrade' '$2' (argument) cmd received...now starting upgrade procedure"
      upgrade $2
    ;;
    upgrade-img)
      echo "'upgrade-img' '$2' (argument) cmd received...now starting full image upgrade"
      upgrade_img $2
    ;;
    *)
      echo "unknown cmd received '$1'"
    ;;
  esac
}

function entry() {
  echo "Running as daemon"
  while true; do
    cmd="$(cat /var/lib/ucentral/upgrade_pipe)";
    handle_pipe_cmd $cmd
  done
}

mkfifo $pipe 2>/dev/null || true
chmod 666 $pipe
entry </dev/null >$logs_f 2>&1
