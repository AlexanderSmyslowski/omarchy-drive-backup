const assert = require("node:assert/strict")
const { test } = require("node:test")
const model = require("../Model.js")

test("the schedule is shown only when the engine can report it truthfully", () => {
  const legacy = model.parseStatus('{"schedule":"manual","status":"success"}')
  assert.equal(legacy.scheduleCanChange, false)
  assert.equal(model.scheduleText(legacy), "Update Drive Backup to view the schedule")

  for (const [mode, label] of [
    ["hourly", "Every hour"], ["daily", "Daily from 20:00"], ["manual", "Manual only"], ["off", "Automatic backups off"]
  ]) {
    const doc = model.parseStatus(JSON.stringify({ schedule: mode, schedule_can_change: true }))
    assert.equal(doc.scheduleCanChange, true)
    assert.equal(model.scheduleText(doc), label)
  }

  const unavailable = model.parseStatus('{"schedule":"unknown","schedule_can_change":false}')
  assert.equal(unavailable.scheduleCanChange, false)
  assert.equal(model.scheduleText(unavailable), "Timer unavailable")
})
