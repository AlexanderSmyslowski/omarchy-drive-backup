const assert = require("node:assert/strict")
const { test } = require("node:test")
const model = require("../Model.js")

const now = 1800000000

for (const [outcome, headline] of [
  ["cancelled", "Last backup was cancelled"],
  ["interrupted", "Last backup was interrupted"]
]) {
  test(`a recent success does not hide a ${outcome} run`, () => {
    const doc = model.parseStatus(JSON.stringify({
      status: outcome,
      last_run: { status: outcome, started_at: now - 120 },
      last_success_at: now - 3600
    }))

    const state = model.classify(doc, now)
    assert.equal(state, outcome)
    assert.equal(model.headline(state, doc, now), headline)
    assert.equal(doc.lastSuccessAt, now - 3600)
    assert.equal(model.isAlert(state), true)
    assert.notEqual(model.icon(state, true), model.icon("success", true))
  })
}
