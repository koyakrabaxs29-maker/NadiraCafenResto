import fs from 'node:fs'
import path from 'node:path'

const root = 'D:/Aplikasi/NadiraCafe'
const srcDir = path.join(root, 'frontend/src')
const idPath = path.join(root, 'frontend/src/locales/id.json')
const enPath = path.join(root, 'frontend/src/locales/en.json')

const readJson = (p) => JSON.parse(fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, ''))
const writeJson = (p, obj) => fs.writeFileSync(p, JSON.stringify(obj, null, 2).replace(/\n/g, '\r\n') + '\r\n', 'utf8')

const flatten = (obj, prefix = '', out = new Map()) => {
  for (const [k, v] of Object.entries(obj || {})) {
    const key = prefix ? `${prefix}.${k}` : k
    if (v && typeof v === 'object' && !Array.isArray(v)) flatten(v, key, out)
    else out.set(key, String(v))
  }
  return out
}

const unflatten = (map) => {
  const res = {}
  for (const key of [...map.keys()].sort()) {
    const parts = key.split('.')
    let cur = res
    for (let i = 0; i < parts.length - 1; i++) {
      cur[parts[i]] ??= {}
      cur = cur[parts[i]]
    }
    cur[parts.at(-1)] = map.get(key)
  }
  return res
}

const walk = (dir, acc = []) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) walk(full, acc)
    else if (/\.(vue|ts|js)$/.test(entry.name) && !full.includes(`${path.sep}locales${path.sep}`)) acc.push(full)
  }
  return acc
}

const idMap = flatten(readJson(idPath))
const enMap = flatten(readJson(enPath))
const usedKeys = new Set()

const keyRegex = /\b(?:i18n\.global\.)?t\(\s*['"`]([^'"`]+)['"`]/g
for (const file of walk(srcDir)) {
  const content = fs.readFileSync(file, 'utf8')
  for (const match of content.matchAll(keyRegex)) usedKeys.add(match[1])
}

let addedId = 0
let addedEn = 0
for (const key of [...usedKeys].sort()) {
  if (!idMap.has(key) && enMap.has(key)) { idMap.set(key, enMap.get(key)); addedId++ }
  if (!enMap.has(key) && idMap.has(key)) { enMap.set(key, idMap.get(key)); addedEn++ }
}

for (const key of idMap.keys()) {
  if (!enMap.has(key)) { enMap.set(key, idMap.get(key)); addedEn++ }
}
for (const key of enMap.keys()) {
  if (!idMap.has(key)) { idMap.set(key, enMap.get(key)); addedId++ }
}

writeJson(idPath, unflatten(idMap))
writeJson(enPath, unflatten(enMap))

console.log(`Used keys: ${usedKeys.size} | Total: ${idMap.size} | Synced ID: +${addedId}, EN: +${addedEn}`)