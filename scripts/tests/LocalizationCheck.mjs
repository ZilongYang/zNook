#!/usr/bin/env node
// Localization audit for the English Base + zh-Hans String Catalog.
//
//   node scripts/tests/LocalizationCheck.mjs
//
// Checks:
//   - Nook/Localizable.xcstrings and Nook/InfoPlist.xcstrings parse and have the expected shape.
//   - Every catalog key has an en value equal to the key and a non-empty zh-Hans translation.
//   - Format placeholders match between the key and its zh-Hans translation.
//   - No hardcoded Chinese remains in the app / local package Swift sources.
//   - Direct literal localization calls and SwiftUI literals exist in the catalog.
//   - If a Debug build's .stringsdata exists, every extracted key is in the catalog.
//   - InfoPlist.xcstrings covers the camera and microphone usage descriptions in Info.plist.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const errors = [];
const fail = (message) => errors.push(message);

function read(file) {
  return fs.readFileSync(path.join(root, file), "utf8");
}

function parseJSON(file) {
  try {
    return JSON.parse(read(file));
  } catch (error) {
    fail(`${file}: invalid JSON (${error.message})`);
    return null;
  }
}

function walk(dir, predicate, out = []) {
  const full = path.join(root, dir);
  if (!fs.existsSync(full)) return out;
  for (const entry of fs.readdirSync(full, { withFileTypes: true })) {
    const rel = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (["ThirdParty", "Checks", "Tests", "build", "Resources", ".git"].includes(entry.name)) continue;
      walk(rel, predicate, out);
    } else if (predicate(rel)) {
      out.push(rel);
    }
  }
  return out;
}

function swiftUnescape(literal) {
  let out = "";
  for (let i = 0; i < literal.length; i++) {
    if (literal[i] !== "\\") {
      out += literal[i];
      continue;
    }
    const next = literal[++i];
    if (next === "n") out += "\n";
    else if (next === "t") out += "\t";
    else if (next === "r") out += "\r";
    else if (next === '"') out += '"';
    else if (next === "'") out += "'";
    else if (next === "\\") out += "\\";
    else if (next === "u" && literal[i + 1] === "{") {
      const close = literal.indexOf("}", i + 2);
      if (close > 0) {
        out += String.fromCodePoint(parseInt(literal.slice(i + 2, close), 16));
        i = close;
      }
    } else {
      out += "\\" + (next ?? "");
    }
  }
  return out;
}

function placeholders(value) {
  const result = [];
  const re = /%(?:(\d+)\$)?(?:@|lld|ld|llu|lu|d|i|u|f|s|%)/g;
  let next = 1;
  for (const match of value.matchAll(re)) {
    if (match[0] === "%%") continue;
    const index = match[1] ? Number(match[1]) : next++;
    const type = match[0].replace(/^%\d+\$/, "").replace(/^%/, "");
    result.push(`${index}:${type}`);
  }
  return result.sort();
}

function checkStringUnit(owner, key, value, language) {
  if (typeof value !== "string" || value.length === 0) {
    fail(`${owner}: ${JSON.stringify(key)} has no ${language} value`);
    return;
  }
  if (value.includes("...")) fail(`${owner}: ${JSON.stringify(key)} ${language} uses "..." instead of "…"`);
}

// ---- Localizable.xcstrings ----

const catalogFile = "Nook/Localizable.xcstrings";
const catalog = parseJSON(catalogFile);
const keys = new Set();
if (catalog) {
  if (catalog.sourceLanguage !== "en") fail(`${catalogFile}: sourceLanguage must be en`);
  if (!catalog.strings || typeof catalog.strings !== "object") fail(`${catalogFile}: missing strings table`);
  for (const [key, entry] of Object.entries(catalog.strings ?? {})) {
    if (!key) {
      fail(`${catalogFile}: empty key`);
      continue;
    }
    keys.add(key);
    if (key.includes("...")) fail(`${catalogFile}: key ${JSON.stringify(key)} uses "..." instead of "…"`);
    const localizations = entry.localizations ?? {};
    const en = localizations.en?.stringUnit;
    const zh = localizations["zh-Hans"]?.stringUnit;
    checkStringUnit(catalogFile, key, en?.value, "en");
    checkStringUnit(catalogFile, key, zh?.value, "zh-Hans");
    if (en && en.value !== key) fail(`${catalogFile}: en value for ${JSON.stringify(key)} must equal the key (got ${JSON.stringify(en.value)})`);
    if (en?.state !== "translated" || zh?.state !== "translated") {
      fail(`${catalogFile}: ${JSON.stringify(key)} must be marked translated in both languages`);
    }
    if (typeof en?.value === "string" && typeof zh?.value === "string") {
      const a = placeholders(en.value).join(",");
      const b = placeholders(zh.value).join(",");
      if (a !== b) fail(`${catalogFile}: placeholders differ for ${JSON.stringify(key)}: en [${a}] vs zh-Hans [${b}]`);
    }
  }
}

// ---- InfoPlist.xcstrings + Info.plist ----

const infoCatalogFile = "Nook/InfoPlist.xcstrings";
const infoCatalog = parseJSON(infoCatalogFile);
if (infoCatalog) {
  if (infoCatalog.sourceLanguage !== "en") fail(`${infoCatalogFile}: sourceLanguage must be en`);
  for (const key of ["NSCameraUsageDescription", "NSMicrophoneUsageDescription"]) {
    const entry = infoCatalog.strings?.[key];
    const en = entry?.localizations?.en?.stringUnit?.value;
    const zh = entry?.localizations?.["zh-Hans"]?.stringUnit?.value;
    if (!en || !zh) fail(`${infoCatalogFile}: ${key} needs both en and zh-Hans values`);
    const plist = read("Nook/Info.plist");
    const found = plist.match(new RegExp(`<key>${key}</key>\\s*<string>([\\s\\S]*?)</string>`));
    if (found && en && found[1].trim() !== en) {
      fail(`${infoCatalogFile}: en value for ${key} does not match Nook/Info.plist`);
    }
  }
}

// ---- Swift sources ----

const swiftFiles = [
  ...walk("App", (f) => f.endsWith(".swift")),
  ...walk("Nook", (f) => f.endsWith(".swift")),
  ...walk("Navigation", (f) => f.endsWith(".swift")),
  ...walk("Onboarding", (f) => f.endsWith(".swift")),
  ...walk("CommandPalette", (f) => f.endsWith(".swift")),
  ...walk("UI", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookUI/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookSettings/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookWeb/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookTweaks/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookBlocker/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookDesign/Sources", (f) => f.endsWith(".swift")),
  ...walk("Packages/NookTabsCore/Sources", (f) => f.endsWith(".swift")),
];

function stripSwiftComments(source) {
  let out = "";
  let i = 0;
  let string = false;
  let triple = false;
  let lineComment = false;
  let blockComment = false;
  while (i < source.length) {
    if (lineComment) {
      if (source[i] === "\n") {
        lineComment = false;
        out += "\n";
      }
      i++;
      continue;
    }
    if (blockComment) {
      if (source.startsWith("*/", i)) {
        blockComment = false;
        i += 2;
      } else {
        if (source[i] === "\n") out += "\n";
        i++;
      }
      continue;
    }
    if (string) {
      if (source.startsWith('"""', i)) {
        out += '"""';
        i += 3;
        string = false;
        triple = false;
        continue;
      }
      if (!triple && source[i] === "\\") {
        out += source[i] + (source[i + 1] ?? "");
        i += 2;
        continue;
      }
      out += source[i];
      if (!triple && source[i] === '"') string = false;
      i++;
      continue;
    }
    if (source.startsWith("//", i)) {
      lineComment = true;
      i += 2;
      continue;
    }
    if (source.startsWith("/*", i)) {
      blockComment = true;
      i += 2;
      continue;
    }
    if (source.startsWith('"""', i)) {
      string = true;
      triple = true;
      out += '"""';
      i += 3;
      continue;
    }
    if (source[i] === '"') {
      string = true;
      out += '"';
      i++;
      continue;
    }
    out += source[i];
    i++;
  }
  return out;
}

const directLiteral = /\b(Text|Button|Label|Toggle|Section|Picker|TextField|SecureField|Stepper|Link|Menu|DisclosureGroup|GroupBox|ProgressView|LabeledContent|ContentUnavailableView|alert|confirmationDialog|help|accessibilityLabel|accessibilityHint|navigationTitle)\s*\(\s*"((?:[^"\\]|\\.)*)"\s*[,)]/g;
const localizedLiteral = /\b(?:String\s*\(\s*localized:\s*|NSLocalizedString\s*\(\s*)"((?:[^"\\]|\\.)*)"\s*[,)]/g;
const swiftUIMethods = /\b(?:help|accessibilityLabel|accessibilityHint|navigationTitle)\s*\(\s*"((?:[^"\\]|\\.)*)"\s*[,)]/g;

for (const file of swiftFiles) {
  const raw = read(file);
  const code = stripSwiftComments(raw);
  const han = code.match(/[\u3400-\u9fff\u3000-\u303f\uff00-\uffef]/u);
  if (han) {
    const line = code.slice(0, code.indexOf(han[0])).split("\n").length;
    fail(`${file}:${line}: hardcoded Chinese/fullwidth text in source (use the String Catalog)`);
  }
  for (const match of code.matchAll(directLiteral)) {
    const literal = match[2];
    if (!literal || literal.includes("\\(")) continue;
    const value = swiftUnescape(literal);
    if (!keys.has(value)) fail(`${file}: literal ${JSON.stringify(value)} from ${match[1]} is missing from ${catalogFile}`);
  }
  for (const match of code.matchAll(localizedLiteral)) {
    const literal = match[1];
    if (!literal || literal.includes("\\(")) continue;
    const value = swiftUnescape(literal);
    if (!keys.has(value)) fail(`${file}: String(localized:) literal ${JSON.stringify(value)} is missing from ${catalogFile}`);
  }
  for (const match of code.matchAll(swiftUIMethods)) {
    const literal = match[1];
    if (!literal || literal.includes("\\(")) continue;
    const value = swiftUnescape(literal);
    if (!keys.has(value)) fail(`${file}: literal ${JSON.stringify(value)} is missing from ${catalogFile}`);
  }
}

// ---- Optional extraction coverage (Debug build present) ----

const intermediates = path.join(root, "build/Build/Intermediates.noindex");
for (const target of ["Nook", "NookUI", "NookSettings", "NookBlocker", "NookWeb", "NookTweaks", "NookDesign", "NookTabsCore"]) {
  const dir = path.join(intermediates, `${target}.build`);
  if (!fs.existsSync(dir)) continue;
  for (const file of walk(path.relative(root, dir), (f) => f.endsWith(".stringsdata") && !f.endsWith("ExtractedAppShortcutsMetadata.stringsdata"))) {
    let data;
    try {
      data = JSON.parse(read(file));
    } catch {
      continue;
    }
    for (const items of Object.values(data.tables ?? {})) {
      for (const item of items) {
        if (item.key && !keys.has(item.key)) {
          fail(`${file}: extracted key ${JSON.stringify(item.key)} is missing from ${catalogFile}`);
        }
      }
    }
  }
}

if (errors.length) {
  console.error(`Localization check failed (${errors.length}):`);
  for (const error of errors.slice(0, 80)) console.error("  " + error);
  if (errors.length > 80) console.error(`  ... and ${errors.length - 80} more`);
  process.exit(1);
}
console.log(`Localization check passed: ${keys.size} catalog keys, ${swiftFiles.length} Swift files`);
