import fs from 'node:fs'
import path from 'node:path'

const root = 'D:/Aplikasi/NadiraCafe'
const idPath = path.join(root, 'frontend/src/locales/id.json')
const enPath = path.join(root, 'frontend/src/locales/en.json')
const cachePath = path.join(root, 'scripts/.i18n-cache.json')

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

// Lindungi placeholder & istilah teknis agar tidak diubah mesin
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

async function translateGoogle(text) {
  const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=id&tl=en&dt=t&q=${encodeURIComponent(text)}`
  const res = await fetch(url)
  if (!res.ok) throw new Error(`Google HTTP ${res.status}`)
  const data = await res.json()
  return (data?.[0] || []).map((row) => row?.[0] || '').join('').trim()
}

async function translateMyMemory(text) {
  const url = `https://api.mymemory.translated.net/get?q=${encodeURIComponent(text)}&langpair=id|en`
  const res = await fetch(url)
  if (!res.ok) throw new Error(`MyMemory HTTP ${res.status}`)
  const data = await res.json()
  const out = data?.responseData?.translatedText
  if (!out) throw new Error('Empty MyMemory response')
  return String(out).trim()
}

async function translateIdToEn(text, cache) {
  if (cache[text]) return cache[text]
  const { protectedText, tokens } = protectTokens(text)
  let translated = ''
  try {
    translated = await translateGoogle(protectedText)
  } catch {
    translated = await translateMyMemory(protectedText)
  }
  const finalText = restoreTokens(translated || text, tokens)
  cache[text] = finalText
  return finalText
}

const idMap = flatten(readJson(idPath))
const enMap = flatten(readJson(enPath))
const cache = readJson(cachePath, {})

let translatedCount = 0
for (const [key, idVal] of idMap.entries()) {
  const enVal = enMap.get(key)
  const needsTranslate = !enVal || enVal.trim() === '' || (enVal === idVal && /[a-zA-Z]{3,}/.test(idVal))
  if (!needsTranslate) continue

  try {
    const enResult = await translateIdToEn(idVal, cache)
    enMap.set(key, enResult)
    translatedCount++
    console.log(`[EN] ${key}: "${idVal}" -> "${enResult}"`)
  } catch (err) {
    console.warn(`[SKIP] ${key}: ${err.message}`)
    if (!enVal) enMap.set(key, idVal)
  }
}

writeJson(enPath, unflatten(enMap))
writeJson(cachePath, cache)
console.log(`Done. Auto-translated keys: ${translatedCount} | Total EN keys: ${enMap.size}`)