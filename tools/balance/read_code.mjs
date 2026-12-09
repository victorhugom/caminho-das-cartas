// M4.0b — historical "DATA READ FROM THE CODE", now a VERSIONED SNAPSHOT (Sprint 06).
//
// Until Sprint 05 this script extracted the card numbers with regular expressions over AbilityTuning.gd. Since Sprint 06
// the six original cards are CardDefinition resources (cards/defs/*.tres) and those tables no longer exist, so the
// historical reports (run_m4_0b / run_m4_5 / run_earth_spikes: the 30 MP economy, M4.5 numbers) are reproduced from the
// frozen snapshot data/legacy/code_baseline_m4_5.json, which is exactly what the regex reader produced at commit 8a8e287
// (see the git history of this file for the extractor). The CURRENT game is simulated by catalog_sim.mjs from
// data/catalog.json (tools\export-catalog.ps1), never by reading scripts.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
export const SNAPSHOT = join(here, "data", "legacy", "code_baseline_m4_5.json");

/** The frozen M4.5 baseline (30 MP economy, per-card numbers, enemies, player). */
export function readCode() {
	return JSON.parse(readFileSync(SNAPSHOT, "utf8"));
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
	console.log(JSON.stringify(readCode(), null, 1));
}
