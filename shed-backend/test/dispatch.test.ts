import assert from "node:assert/strict";
import { test } from "node:test";
import { pickRider } from "../src/domain/dispatch.js";

const now = new Date("2026-12-29T12:00:00Z");
const ago = (id: string, mins: number | null) => ({
  id,
  lastAssignedAt: mins === null ? null : new Date(now.getTime() - mins * 60_000),
});
const last = (max: number) => max - 1;

test("no riders online means no assignment", () => {
  assert.equal(pickRider([], now), undefined);
});

test("everyone was assigned in the last 10 minutes: the least recent one is picked", () => {
  assert.equal(pickRider([ago("a", 2), ago("b", 9), ago("c", 5)], now, last)?.id, "b");
});

test("nobody was assigned in the last 10 minutes: the pick is random", () => {
  const riders = [ago("a", null), ago("b", 11), ago("c", 300)];
  assert.equal(pickRider(riders, now, () => 0)?.id, "a");
  assert.equal(pickRider(riders, now, last)?.id, "c");
  const seen = new Set(Array.from({ length: 300 }, () => pickRider(riders, now)?.id));
  assert.equal(seen.size, 3);
});

test("a rider with a recent order is skipped while others are free", () => {
  const riders = [ago("busy", 9), ago("free", 10), ago("new", null)];
  for (let i = 0; i < 50; i++) assert.notEqual(pickRider(riders, now)?.id, "busy");
});
