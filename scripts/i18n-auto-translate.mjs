import fs from 'node:fs'
import path from 'node:path'

const root = 'D:/Aplikasi/NadiraCafe'
const idPath = path.join(root, 'frontend/src/locales/id.json')
const enPath = path.join(root, 'frontend/src/locales/en.json')
const glossaryPath = path.join(root, 'scripts/i18n-glossary.json')
const cachePath = path.join(root, 'scripts/.i18n-cache.json')

const args = new Set(process.argv.slice(2))
const forceAll = args.has('--force')

const readJson = (p, fallback = {}) =>
  fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, '')) : fallback

const writeJson = (p, obj) =>
  fs.writeFileSync(p, JSON.stringify(obj, null, 2).replace(/\n/g, '\r\n') + '\r\n', 'utf8')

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

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

function extractPlaceholders(str) {
  return [...str.matchAll(/\{[^}]+\}/g)].map((m) => m[0]).sort()
}

function protectTokens(text) {
  const tokens = []
  const protectedText = text.replace(/(\{[^}]+\}|\b(?:IDR|RBAC|POS|QRIS|CSV|API|ID)\b)/g, (m) => {
    const idx = tokens.length
    tokens.push(m)
    return `__TOK${idx}__`
  })
  return { protectedText, tokens }
}

function restoreTokens(text, tokens) {
  return text.replace(/__TOK(\d+)__/g, (_, i) => tokens[Number(i)] ?? '')
}

async function fetchWithRetry(url, attempts = 3) {
  let lastErr
  for (let i = 0; i < attempts; i++) {
    try {
      const res = await fetch(url)
      if (!res.ok) throw new Error(`HTTP ${res.status}`)
      return await res.json()
    } catch (err) {
      lastErr = err
      await sleep(250 * (i + 1))
    }
  }
  throw lastErr
}

async function translateGoogle(text) {
  const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=id&tl=en&dt=t&q=${encodeURIComponent(text)}`
  const data = await fetchWithRetry(url)
  return (data?.[0] || []).map((row) => row?.[0] || '').join('').trim()
}

async function translateMyMemory(text) {
  const url = `https://api.mymemory.translated.net/get?q=${encodeURIComponent(text)}&langpair=id|en`
  const data = await fetchWithRetry(url)
  const out = data?.responseData?.translatedText
  if (!out) throw new Error('Empty MyMemory response')
  return String(out).trim()
}

const idMap = flatten(readJson(idPath))
const enMap = flatten(readJson(enPath))
const glossary = readJson(glossaryPath, { lockedKeys: {}, terms: {} })
const cache = readJson(cachePath, {})

const lockedKeys = glossary.lockedKeys || {}
const terms = glossary.terms || {}

let translatedCount = 0
let lockedCount = 0
let reviewCount = 0

for (const [key, idVal] of idMap.entries()) {
  if (Object.prototype.hasOwnProperty.call(lockedKeys, key)) {
    const lockedVal = String(lockedKeys[key])
    if (enMap.get(key) !== lockedVal) {
      enMap.set(key, lockedVal)
      lockedCount++
    }
    continue
  }

  if (Object.prototype.hasOwnProperty.call(terms, idVal)) {
    const termVal = String(terms[idVal])
    if (enMap.get(key) !== termVal) {
      enMap.set(key, termVal)
      translatedCount++
    }
    continue
  }

  const enVal = enMap.get(key)
  const looksBroken = typeof enVal === 'string' && /o'clock/i.test(enVal)
  const needsTranslate =
    forceAll ||
    looksBroken ||
    !enVal ||
    enVal.trim() === '' ||
    (enVal === idVal && /[a-zA-Z]{3,}/.test(idVal))

  if (!needsTranslate) continue

  const cacheKey = `${idVal}`
  if (!forceAll && !looksBroken && cache[cacheKey]) {
    enMap.set(key, cache[cacheKey])
    continue
  }

  const { protectedText, tokens } = protectTokens(idVal)
  try {
    let raw = ''
    try {
      raw = await translateGoogle(protectedText)
    } catch {
      raw = await translateMyMemory(protectedText)
    }
    const candidate = restoreTokens(raw || idVal, tokens)
    const srcPh = extractPlaceholders(idVal)
    const dstPh = extractPlaceholders(candidate)
    if (JSON.stringify(srcPh) !== JSON.stringify(dstPh)) {
      reviewCount++
      console.warn(`[REVIEW_PH] ${key}: placeholder mismatch -> keeping ID`)
      enMap.set(key, idVal)
      continue
    }
    enMap.set(key, candidate)
    cache[cacheKey] = candidate
    translatedCount++
    console.log(`[EN] ${key}: "${idVal}" -> "${candidate}"`)
    await sleep(120)
  } catch (err) {
    console.warn(`[SKIP] ${key}: ${err.message}`)
    if (!enVal) enMap.set(key, idVal)
  }
}

writeJson(enPath, unflatten(enMap))
writeJson(cachePath, cache)
console.log(
  `Done. Auto-translated: ${translatedCount} | Locked: ${lockedCount} | Review: ${reviewCount} | Total EN: ${enMap.size}`
)