import { existsSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const electronRoot = path.resolve(__dirname, "../../..");

describe("Electron scaffold parity", () => {
  it("contains the planned source and test directories", () => {
    for (const relativePath of [
      "src/main",
      "src/preload",
      "src/renderer",
      "src/shared",
      "tests",
      "tests/fixtures",
    ]) {
      expect(
        existsSync(path.join(electronRoot, relativePath)),
        relativePath,
      ).toBe(true);
    }
  });
});
