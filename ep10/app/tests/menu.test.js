const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");

const site = path.join(__dirname, "..", "public");
const menu = JSON.parse(fs.readFileSync(path.join(site, "menu.json"), "utf8"));

test("every price is between 99 and 999 rupees", () => {
  for (const item of menu) {
    assert.ok(item.price >= 99 && item.price <= 999, `${item.name} costs ₹${item.price}`);
  }
});

test("every item has a photo", () => {
  for (const item of menu) {
    assert.ok(fs.existsSync(path.join(site, "img", `${item.id}.jpg`)), `no photo for ${item.name}`);
  }
});
