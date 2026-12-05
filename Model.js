// Pure helpers for the Drive Backup widget: naming, status parsing and the
// state rules. No Qt objects here, so the rules stay readable in one place.

// Product name shown in the panel and tooltip. Change it here (and in
// manifest.json "name"/"displayName") when the final name is settled.
var PRODUCT_NAME = "Drive Backup"

// The only program this plugin ever runs, always with fixed arguments.
var COMMAND = "drive-backup"

var INSTALL_HINT = "git clone https://github.com/AlexanderSmyslowski/gdrive-tiger-backup.git &&\n"
  + "  git -C gdrive-tiger-backup checkout --detach 6b883b339ce6c7c1f630039d939f96d316279b13 &&\n"
  + "  gdrive-tiger-backup/packaging/linux/install.sh\n"
  + "drive-backup agent"

// Same threshold as the tool's own Waybar module.
var STALE_HOURS = 36

// Nerd Font (Material Design) glyphs, one per state.
var ICONS = {
  success: String.fromCodePoint(0xF0160),   // cloud-check
  running: String.fromCodePoint(0xF063F),   // cloud-sync
  failure: String.fromCodePoint(0xF09E0),   // cloud-alert
  cancelled: String.fromCodePoint(0xF09E0),
  interrupted: String.fromCodePoint(0xF09E0),
  stale: String.fromCodePoint(0xF09E0),     // cloud-alert
  never: String.fromCodePoint(0xF0163),     // cloud-outline
  missing: String.fromCodePoint(0xF0164),   // cloud-off-outline
  unknown: String.fromCodePoint(0xF0163)
}

// Omarchy's terminal launcher evaluates one shell command. Quote the whole
// search path so spaces, apostrophes and shell punctuation stay in the value.
function terminalCommand(path, action) {
  return "PATH='" + path.split("'").join("'\"'\"'") + "' drive-backup " + action
}

function statusReadError(stderr, stdout) {
  var message = text(stderr).trim() || text(stdout).trim() || "Status check failed."
  message = message.replace(/\s+/g, " ")
  return message.length > 160 ? message.substring(0, 157) + "…" : message
}

function epoch(value) {
  var n = Number(value)
  return isFinite(n) && n > 0 ? Math.floor(n) : null
}

function text(value) {
  return value === undefined || value === null ? "" : String(value)
}

// `drive-backup status --json` → a normalized document, or ok:false.
function parseStatus(raw) {
  var parsed
  try {
    parsed = JSON.parse(String(raw || ""))
  } catch (e) {
    return { ok: false }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return { ok: false }
  var run = parsed.last_run && typeof parsed.last_run === "object" ? parsed.last_run : null
  var dests = Array.isArray(parsed.destinations) ? parsed.destinations : []
  return {
    ok: true,
    status: text(parsed.status) || "never",
    lastRun: run ? {
      status: text(run.status),
      startedAt: epoch(run.started_at),
      finishedAt: epoch(run.finished_at),
      target: text(run.target),
      reason: text(run.reason),
      trigger: text(run.trigger)
    } : null,
    lastSuccessAt: epoch(parsed.last_success_at),
    progress: parsed.progress && typeof parsed.progress === "object" ? {
      area: text(parsed.progress.area),
      phase: text(parsed.progress.phase),
      percent: typeof parsed.progress.percent === "number" && parsed.progress.percent >= 0
        ? Math.min(100, Math.round(parsed.progress.percent)) : null,
      detail: text(parsed.progress.detail)
    } : null,
    schedule: text(parsed.schedule),
    paused: parsed.paused === true,
    destinations: dests.filter(function(d) { return d && typeof d === "object" }).map(function(d) {
      return {
        target: text(d.target),
        destination: text(d.destination),
        device: text(d.device),
        lastSuccess: epoch(d.last_success),
        lastFailure: epoch(d.last_failure),
        lastStatus: text(d.last_status)
      }
    })
  }
}

function hoursSince(t, nowSec) {
  return t === null || t === undefined ? null : Math.max(0, Math.floor((nowSec - t) / 3600))
}

function classify(doc, nowSec, lastError) {
  if (lastError || !doc) return "unknown"
  var hours = hoursSince(doc.lastSuccessAt, nowSec)
  if (["running", "failure", "cancelled", "interrupted"].indexOf(doc.status) !== -1) return doc.status
  if (doc.lastSuccessAt === null) return "never"
  if (hours >= STALE_HOURS) return "stale"
  return "success"
}

function isAlert(state) {
  return ["failure", "stale", "cancelled", "interrupted"].indexOf(state) !== -1
}

function icon(state, installed) {
  if (!installed) return ICONS.missing
  return ICONS[state] || ICONS.unknown
}

// Short bar label: the percent while a backup runs, otherwise the hours since
// the last success, as in the Waybar module.
function barLabel(doc, nowSec) {
  if (doc && doc.status === "running" && doc.progress && doc.progress.percent !== null)
    return doc.progress.percent + "%"
  var hours = doc ? hoursSince(doc.lastSuccessAt, nowSec) : null
  return hours === null ? "" : hours + "h"
}

function pad(n) {
  return n < 10 ? "0" + n : String(n)
}

function formatTime(t) {
  if (t === null || t === undefined) return "–"
  var d = new Date(t * 1000)
  return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
    + " " + pad(d.getHours()) + ":" + pad(d.getMinutes())
}

function ago(t, nowSec) {
  if (t === null || t === undefined) return ""
  var s = Math.max(0, nowSec - t)
  if (s < 90) return "just now"
  if (s < 3600) return Math.round(s / 60) + " min ago"
  if (s < 172800) return Math.floor(s / 3600) + " h ago"
  return Math.floor(s / 86400) + " days ago"
}

function timeWithAgo(t, nowSec) {
  if (t === null || t === undefined) return "never"
  return formatTime(t) + " (" + ago(t, nowSec) + ")"
}

function headline(state, doc, nowSec) {
  switch (state) {
  case "running":
    return doc && doc.progress && doc.progress.percent !== null
      ? "Backing up · " + doc.progress.percent + " %" : "Backing up…"
  case "cancelled": return "Last backup cancelled"
  case "interrupted": return "Last backup interrupted"
  case "failure": return "Last backup failed"
  case "never": return "No successful backup yet"
  case "stale": return "Last success " + ago(doc.lastSuccessAt, nowSec)
  case "success": return "Backed up " + ago(doc.lastSuccessAt, nowSec)
  }
  return "Checking…"
}

function lastRunText(doc) {
  if (!doc || !doc.lastRun) return "never"
  var t = doc.lastRun.finishedAt !== null ? doc.lastRun.finishedAt : doc.lastRun.startedAt
  var when = t === null ? "" : formatTime(t)
  var what = doc.lastRun.status || "unknown"
  return when === "" ? what : when + " · " + what
}

// "Shared Drive · step 3/3 · 37 %" while a backup runs, "" otherwise.
function progressText(doc) {
  if (!doc || doc.status !== "running" || !doc.progress) return ""
  var p = doc.progress, parts = []
  if (p.area) parts.push(p.area)
  if (p.phase) parts.push("step " + p.phase)
  if (p.percent !== null) parts.push(p.percent + " %")
  return parts.join(" · ")
}

function progressDetail(doc) {
  return doc && doc.status === "running" && doc.progress ? doc.progress.detail : ""
}

function progressFraction(doc) {
  return doc && doc.status === "running" && doc.progress && doc.progress.percent !== null
    ? doc.progress.percent / 100 : -1
}

function scheduleText(doc) {
  if (!doc) return "–"
  var s = doc.schedule || "–"
  return doc.paused ? s + " (paused)" : s
}

function destinationTitle(d) {
  var name = d.device
  if (!name) {
    var parts = String(d.destination || "").split("/").filter(function(p) { return p !== "" })
    name = parts.length > 0 ? parts[parts.length - 1] : d.destination
  }
  return (d.target ? d.target + " · " : "") + (name || "–")
}

function destinationMeta(d, nowSec) {
  var success = d.lastSuccess === null ? "no success yet" : "last success " + ago(d.lastSuccess, nowSec)
  return success + (d.lastStatus ? " · last run " + d.lastStatus : "")
}

function tooltip(installed, state, doc, nowSec) {
  if (!installed) return PRODUCT_NAME + ": " + COMMAND + " is not installed"
  if (!doc) return PRODUCT_NAME
  return PRODUCT_NAME + ": " + headline(state, doc, nowSec)
}

if (typeof module !== "undefined") {
  module.exports = {
    statusReadError: statusReadError,
    terminalCommand: terminalCommand,
    parseStatus: parseStatus,
    classify: classify,
    barLabel: barLabel,
    progressText: progressText,
    headline: headline,
    hoursSince: hoursSince
  }
}
