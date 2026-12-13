import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Headless service: while the bar's Stay Awake toggle is on, turns displays off
// (DPMS) after timeoutSeconds of no input, without locking or suspending, so
// background work keeps running. With Stay Awake off it never turns them off
// and Omarchy's own idle.screensaver / idle.lock apply. Hyprland's
// mouse_move_enables_dpms / key_press_enables_dpms wake the displays; this
// service also runs omarchy-system-wake on activity to restore brightness.
// Honours Wayland idle inhibitors (video, etc.) and the D-Bus
// org.freedesktop.ScreenSaver inhibits tracked by Omarchy's idle service
// (Steam games, browsers). Gamepad input never reaches the compositor's idle
// timer, so those inhibits are the only sign that a controller game is being
// played. Steam drops and re-takes its inhibit for a few minutes at a time,
// so displays go off only after clearChecksNeeded consecutive inhibit-free
// checks; the monitor fires that much early to keep the total at
// timeoutSeconds. Polling continues while the displays are off, so an app
// taking an inhibit (a controller picked up again) wakes them.
Item {
  id: root

  // Injected by omarchy-shell.
  property var shell: null
  property var manifest: null
  property string omarchyPath: ""

  readonly property int timeoutSeconds: 600
  readonly property int checkIntervalSeconds: 30
  readonly property int clearChecksNeeded: 8
  readonly property int monitorTimeoutSeconds: Math.max(1, timeoutSeconds - checkIntervalSeconds * (clearChecksNeeded - 1))
  readonly property string stayAwakePath: Quickshell.env("HOME") + "/.local/state/omarchy/indicators/stay-awake"

  property bool blanked: false
  property int clearChecks: 0
  property bool loggedInhibit: false

  function log(message) {
    console.log("display-sleep: " + message)
  }

  function run(process, command) {
    if (process.running) return
    process.command = ["bash", "-lc", command]
    process.running = true
  }

  function handleIdleChanged() {
    if (idleMonitor.isIdle) {
      root.clearChecks = 0
      root.loggedInhibit = false
      checkInhibitors()
      checkTimer.restart()
    } else {
      checkTimer.stop()
      wake()
    }
  }

  function wake() {
    if (!root.blanked) return
    root.blanked = false
    run(wakeProcess, "omarchy-system-wake")
  }

  // Exit 0: no app inhibit. Exit 1: inhibited. Anything else: status unknown,
  // treated as clear so a broken idle service cannot keep the displays on.
  function checkInhibitors() {
    run(inhibitProcess, "omarchy-shell idle status | jq -e '.appInhibitors | length == 0' >/dev/null")
  }

  function handleInhibitCheck(exitCode) {
    if (!idleMonitor.isIdle) return
    if (exitCode === 1) {
      root.clearChecks = 0
      if (root.blanked) {
        log("an app took an idle inhibit, displays on")
        wake()
      } else if (!root.loggedInhibit) {
        root.loggedInhibit = true
        log("no input for " + root.monitorTimeoutSeconds + "s, but an app holds an idle inhibit; displays stay on")
      }
      return
    }
    if (root.blanked) return
    root.clearChecks += 1
    if (root.clearChecks < root.clearChecksNeeded) return
    root.clearChecks = 0
    // Checked at fire time so toggling Stay Awake applies immediately.
    run(blankProcess, "[[ -f '" + root.stayAwakePath + "' ]] && omarchy-brightness-display off")
  }

  // Exit 0 means Stay Awake is on and the displays were turned off.
  function handleBlankExit(exitCode) {
    if (exitCode !== 0) return
    log("no input and no app inhibit, displays off")
    root.blanked = true
    // Input that arrived while the command was starting saw nothing to wake.
    if (!idleMonitor.isIdle) wake()
  }

  IdleMonitor {
    id: idleMonitor
    enabled: true
    timeout: root.monitorTimeoutSeconds
    respectInhibitors: true
    onIsIdleChanged: root.handleIdleChanged()
  }

  Timer {
    id: checkTimer
    interval: root.checkIntervalSeconds * 1000
    repeat: true
    onTriggered: root.checkInhibitors()
  }

  Process {
    id: inhibitProcess
    onExited: function(exitCode) { root.handleInhibitCheck(exitCode) }
  }

  Process {
    id: blankProcess
    onExited: function(exitCode) { root.handleBlankExit(exitCode) }
  }

  Process {
    id: wakeProcess
  }
}
