// Creates the test database if needed and brings it up to date.
import "./env.js";
import { execFileSync } from "node:child_process";

execFileSync("npx", ["prisma", "migrate", "deploy"], { stdio: ["ignore", "ignore", "inherit"] });
