#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";

const root = process.cwd();
const contentDir = path.join(root, "docs", "content-bank");
const files = fs.readdirSync(contentDir).filter((name) => name.endsWith(".md") && !name.startsWith("audit-")).sort();
const questions = [];
const errors = [];
const warnings = [];
const optionTextCounts = new Map();
const optionSetCounts = new Map();
const explanationCounts = new Map();
const stemCounts = new Map();

function normalize(value) {
  // Preserve Unicode symbols and combining marks used by TIU figural questions.
  return value.toLowerCase().replace(/\*\*/g, "").replace(/[\x60*_]/g, "")
    .replace(/[^\p{L}\p{N}\p{S}\p{M}]+/gu, " ").trim().replace(/\s+/g, " ");
}

for (const file of files) {
  const source = fs.readFileSync(path.join(contentDir, file), "utf8");
  const headings = [...source.matchAll(/^#{2,3}\s+(TWK|TIU|TKP|SKB)-(\d{2,3})\b[^\n]*$/gm)];
  for (let index = 0; index < headings.length; index += 1) {
    const heading = headings[index];
    const start = heading.index + heading[0].length;
    const end = index + 1 < headings.length ? headings[index + 1].index : source.length;
    const block = source.slice(start, end).trim();
    const category = heading[1];
    const id = Number(heading[2]);
    const options = [...block.matchAll(/^\s*([A-E])[.)]\s+(.+?)\s*$/gm)]
      .map((match) => ({ label: match[1], text: match[2].trim() }));
    const labels = options.map((option) => option.label);
    const keyMatches = [...block.matchAll(/\*\*Kunci:\s*([A-E])(?:[.)])?\s*\*\*/gi)];
    const highest = block.match(/Respons dengan skor tertinggi:\s*([A-E])\s*\(([1-5])\)/i);
    const inlineScores = options.map((option) => {
      const match = option.text.match(/\(Skor\s*([1-5])\)/i);
      return match ? Number(match[1]) : null;
    });
    const scoreMap = [...block.matchAll(/\b([A-E])\s*=\s*([1-5])\b/g)]
      .map((match) => ({ label: match[1], score: Number(match[2]) }));
    const stem = block.split(/^\s*A[.)]\s+/m)[0].trim();
    const explanationMatch = block.match(/\*\*(?:Kunci:\s*[A-E][.)]?|Respons dengan skor tertinggi:\s*[A-E]\s*\([1-5]\)\.)\*\*\s*([\s\S]*?)(?=\n\s*###\s|$)/i);
    const explanation = normalize(explanationMatch ? explanationMatch[1] : "");

    questions.push({ category, id, file });
    if (options.length !== 5 || labels.join("") !== "ABCDE") {
      errors.push(category + "-" + String(id).padStart(2, "0") + " in " + file + ": expected exactly one A-E option; found " + (labels.join(",") || "none"));
    }
    if (category !== "TKP" && keyMatches.length !== 1) {
      errors.push(category + "-" + String(id).padStart(2, "0") + " in " + file + ": expected exactly one answer key");
    }
    if (category === "TKP") {
      const inlineValid = inlineScores.length === 5 && inlineScores.every((score) => score !== null);
      const mapValid = scoreMap.length === 5 && new Set(scoreMap.map((item) => item.label)).size === 5;
      if (!inlineValid && !mapValid) errors.push("TKP-" + String(id).padStart(2, "0") + " in " + file + ": expected five option scores");
      if (highest && inlineValid) {
        const max = Math.max(...inlineScores);
        const highestScore = inlineScores[labels.indexOf(highest[1])];
        if (Number(highest[2]) !== max || highestScore !== max) errors.push("TKP-" + String(id).padStart(2, "0") + " in " + file + ": highest-response marker does not match maximum score");
      }
      if (highest && mapValid) {
        const max = Math.max(...scoreMap.map((item) => item.score));
        const highestScore = scoreMap.find((item) => item.label === highest[1])?.score;
        if (Number(highest[2]) !== max || highestScore !== max) errors.push("TKP-" + String(id).padStart(2, "0") + " in " + file + ": highest-response marker does not match score map");
      }
    }

    const normalizedStem = normalize(stem);
    if (normalizedStem) stemCounts.set(normalizedStem, (stemCounts.get(normalizedStem) || 0) + 1);
    const optionSet = options.map((option) => normalize(option.text.replace(/\(Skor\s*[1-5]\)/i, ""))).sort().join(" || ");
    if (optionSet) optionSetCounts.set(optionSet, (optionSetCounts.get(optionSet) || 0) + 1);
    for (const option of options) {
      const normalizedOption = normalize(option.text.replace(/\(Skor\s*[1-5]\)/i, ""));
      if (normalizedOption) optionTextCounts.set(normalizedOption, (optionTextCounts.get(normalizedOption) || 0) + 1);
    }
    if (explanation) explanationCounts.set(explanation, (explanationCounts.get(explanation) || 0) + 1);
  }
}

const expected = { TWK: 200, TIU: 200, TKP: 200, SKB: 200 };
const byCategory = Object.fromEntries(Object.keys(expected).map((category) => [
  category, questions.filter((question) => question.category === category),
]));
for (const [category, target] of Object.entries(expected)) {
  const found = byCategory[category].length;
  if (found !== target) errors.push(category + ": expected " + target + " questions, found " + found);
  const ids = byCategory[category].map((question) => question.id);
  const unique = new Set(ids);
  if (unique.size !== ids.length) errors.push(category + ": duplicate question IDs found");
  for (let id = 1; id <= target; id += 1) {
    if (!unique.has(id)) errors.push(category + ": missing ID " + String(id).padStart(2, "0"));
  }
}

const repeated = (map, minimum = 2) => [...map.entries()].filter((entry) => entry[1] >= minimum).sort((a, b) => b[1] - a[1]);
for (const [stem, count] of repeated(stemCounts)) if (count > 1) warnings.push("Exact duplicate stem (" + count + "x): " + stem.slice(0, 100));
for (const [set, count] of repeated(optionSetCounts, 3)) warnings.push("Repeated five-option set (" + count + "x): " + set.slice(0, 140));
for (const [text, count] of repeated(explanationCounts, 3)) warnings.push("Repeated explanation (" + count + "x): " + text.slice(0, 140));

const repeatedOptions = repeated(optionTextCounts, 10).slice(0, 20);
const severeRepeatedOptions = repeated(optionTextCounts, 50);
const severeRepeatedExplanations = repeated(explanationCounts, 50);
for (const [text, count] of severeRepeatedOptions) {
  errors.push("Excessive repeated option phrase (" + count + "x): " + text.slice(0, 140));
}
for (const [text, count] of severeRepeatedExplanations) {
  errors.push("Excessive repeated explanation (" + count + "x): " + text.slice(0, 140));
}
console.log("CONTENT BANK STRUCTURAL AUDIT");
console.log(JSON.stringify({
  filesScanned: files.length,
  totalQuestions: questions.length,
  categoryCounts: Object.fromEntries(Object.entries(byCategory).map((entry) => [entry[0], entry[1].length])),
  structuralAndQualityGateErrors: errors.length,
  severeRepeatedOptionPhrases: severeRepeatedOptions.length,
  severeRepeatedExplanations: severeRepeatedExplanations.length,
  qualityWarnings: warnings.length,
  repeatedOptionPhrasesTop20: repeatedOptions.map((entry) => ({ count: entry[1], text: entry[0] })),
}, null, 2));
for (const error of errors) console.error("ERROR: " + error);
for (const warning of warnings.slice(0, 40)) console.warn("WARNING: " + warning);
if (warnings.length > 40) console.warn("... " + (warnings.length - 40) + " additional quality warnings omitted");
if (errors.length > 0) process.exitCode = 1;
