const assert = require("node:assert/strict")
const { execFileSync } = require("node:child_process")
const test = require("node:test")
const Model = require("../Model.js")

for (const state of ["cancelled", "interrupted"]) {
  test(state + " stays visible after an earlier successful backup", () => {
    const doc = Model.parseStatus(JSON.stringify({ status: state, last_success_at: 3600 }))
    assert.equal(Model.classify(doc, 7200, ""), state)
    assert.equal(Model.headline(state, doc, 7200), "Last backup " + state)
    assert.equal(Model.barLabel(doc, 7200), "1h")
  })
}

test("a failed refresh makes the reported state unknown until a valid refresh", () => {
  for (const status of ["success", "running"]) {
    const doc = Model.parseStatus(JSON.stringify({ status, last_success_at: 3600 }))
    const error = Model.statusReadError("  ", "\n")
    assert.equal(error, "Status check failed.")
    assert.equal(Model.classify(doc, 7200, error), "unknown")
    assert.equal(Model.classify(doc, 7200, ""), status)
  }
})

test("terminal actions preserve the session search path as one value", () => {
  const path = "/home/a b's/$tools:/usr/bin"
  const command = Model.terminalCommand(path, "check")
  const result = execFileSync("/bin/bash", ["-c",
    'function drive-backup { printf "%s\\n%s" "$PATH" "$1"; }\n' + command], { encoding: "utf8" })
  assert.equal(result, path + "\ncheck")
})
