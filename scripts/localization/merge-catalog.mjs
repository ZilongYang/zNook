#!/usr/bin/env node
// Read-only string extractor for the SwiftPM packages and the app target.
//
// Xcode extracts SwiftUI / String(localized:) keys into .stringsdata files while building, but
// only merges them into a catalog from the IDE. It does not extract SwiftPM package sources in
// a normal build either. Run an extraction build once:
//
//   xcodebuild ... SWIFT_EMIT_LOC_STRINGS=YES build
//
// then run this script. It reads *.stringsdata under build/Build/Intermediates.noindex for the
// app and local package targets and merges any missing English keys into Nook/Localizable.xcstrings.
// Existing translations are never overwritten; new keys without a zh-Hans value are reported so
// they can be translated by hand.
//
//   node scripts/localization/merge-catalog.mjs [--check]
//
// --check exits non-zero when the catalog is missing a key from the build or a key has no
// zh-Hans translation. It does not modify files.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const catalogPath = path.join(root, "Nook/Localizable.xcstrings");
const intermediates = path.join(root, "build/Build/Intermediates.noindex");
const targets = [
  "Nook",
  "NookUI",
  "NookSettings",
  "NookBlocker",
  "NookWeb",
  "NookTweaks",
  "NookDesign",
  "NookTabsCore",
];
const checkOnly = process.argv.includes("--check");

function walk(dir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, out);
    else if (entry.name.endsWith(".stringsdata") && entry.name !== "ExtractedAppShortcutsMetadata.stringsdata") {
      out.push(full);
    }
  }
  return out;
}

const sources = new Map();
for (const target of targets) {
  for (const file of walk(path.join(intermediates, `${target}.build`))) {
    let data;
    try {
      data = JSON.parse(fs.readFileSync(file, "utf8"));
    } catch {
      continue;
    }
    const source = path.relative(root, data.source ?? "");
    if (!source || source.startsWith("..") || !fs.existsSync(path.join(root, source))) continue;
    for (const items of Object.values(data.tables ?? {})) {
      for (const item of items) {
        if (!item.key) continue;
        if (!sources.has(item.key)) sources.set(item.key, new Set());
        sources.get(item.key).add(source);
      }
    }
  }
}

if (sources.size === 0) {
  console.error("No .stringsdata found. Run an extraction build with SWIFT_EMIT_LOC_STRINGS=YES first.");
  process.exit(2);
}

const catalog = JSON.parse(fs.readFileSync(catalogPath, "utf8"));
catalog.sourceLanguage ??= "en";
catalog.version ??= "1.0";
catalog.strings ??= {};

let added = 0;
let missingZh = [];
for (const key of [...sources.keys()].sort()) {
  let entry = catalog.strings[key];
  if (!entry) {
    if (checkOnly) {
      added += 1;
      continue;
    }
    entry = {
      extractionState: "manual",
      localizations: {
        en: { stringUnit: { state: "translated", value: key } },
      },
    };
    catalog.strings[key] = entry;
    added += 1;
  }
  if (!entry.localizations?.["zh-Hans"]) missingZh.push(key);
}

if (!checkOnly) {
  const sorted = {};
  for (const key of Object.keys(catalog.strings).sort()) sorted[key] = catalog.strings[key];
  catalog.strings = sorted;
  fs.writeFileSync(catalogPath, JSON.stringify(catalog, null, 2) + "\n");
}

console.log(
  `${sources.size} extracted keys, ${added} ${checkOnly ? "missing from catalog" : "added"}, ` +
    `${missingZh.length} without zh-Hans`
);
if (missingZh.length) {
  console.log("Missing zh-Hans:");
  for (const key of missingZh.slice(0, 50)) console.log("  " + JSON.stringify(key));
  if (missingZh.length > 50) console.log(`  ... and ${missingZh.length - 50} more`);
}
if (checkOnly && (added > 0 || missingZh.length > 0)) process.exit(1);
