import fs from 'node:fs'
import path from 'node:path'

const root = 'D:/Aplikasi/NadiraCafe/frontend/src'
const skipDirs = new Set(['locales', 'i18n'])
const wordHint = /\b(kas|saldo|masuk|keluar|belanja|operasional|pembukuan|reservasi|tamu|pemesan|menu|meja|antrean|shift|petugas|kanal|nominal|keterangan|riwayat|simpan|batal|hapus|ubah|tambah|cari|filter|periode|laporan|status|catatan|berhasil|gagal|memuat|kosong|belum|semua|akun|refund|audit|pengaturan|keluar|masuk)\b/i

const walk = (dir, acc = []) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (skipDirs.has(entry.name)) continue
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) walk(full, acc)
    else if (/\.(vue|ts)$/.test(entry.name)) acc.push(full)
  }
  return acc
}

const byFile = new Map()
for (const file of walk(root)) {
  const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/)
  const hits = []
  lines.forEach((line, idx) => {
    const trimmed = line.trim()
    if (!trimmed || trimmed.startsWith('<!--') || trimmed.startsWith('//') || trimmed.startsWith('*')) return
    const textMatches = [...trimmed.matchAll(/>([^<>{}\n]+)</g)]
      .map((m) => m[1].trim())
      .filter((s) => s.length >= 3 && wordHint.test(s))
    const attrMatches = [...trimmed.matchAll(/\b(?:placeholder|title|aria-label)=["']([^"']{3,})["']/g)]
      .map((m) => m[1].trim())
      .filter((s) => wordHint.test(s))
    if (textMatches.length || attrMatches.length) {
      hits.push({ line: idx + 1, samples: [...new Set([...textMatches, ...attrMatches])] })
    }
  })
  if (hits.length) byFile.set(path.relative('D:/Aplikasi/NadiraCafe', file), hits)
}

const sorted = [...byFile.entries()].sort((a, b) => b[1].length - a[1].length)
for (const [file, hits] of sorted) {
  console.log(`${String(hits.length).padStart(2, ' ')}  ${file}`)
  for (const h of hits.slice(0, 6)) {
    console.log(`      L${h.line}: ${h.samples.join(' | ')}`)
  }
}