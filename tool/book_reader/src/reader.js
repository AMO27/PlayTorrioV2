// PlayTorrio book reader page. Kindle (MOBI/AZW3), FB2 and CBZ go through
// foliate-js; PDF goes through pdf.js. Talks to book_web_reader_screen.dart.
import 'construct-style-sheets-polyfill'
import 'foliate-js/view.js'

const groupInto = (items, fn, get, set) => {
    let i = 0
    for (const x of items) { const k = fn(x, i++); const a = get(k); if (a) a.push(x); else set(k, [x]) }
}
Object.groupBy ??= (items, fn) => {
    const o = Object.create(null); groupInto(items, fn, k => o[k], (k, v) => { o[k] = v }); return o
}
Map.groupBy ??= (items, fn) => {
    const m = new Map(); groupInto(items, fn, k => m.get(k), (k, v) => m.set(k, v)); return m
}

const q = new URLSearchParams(location.search)
const kind = q.get('kind')
let dark = q.get('dark') !== '0'
let fontSize = Number(q.get('font')) || 16

const queue = []
let ready = false
const send = (name, ...args) => ready
    ? window.flutter_inappwebview.callHandler(name, ...args)
    : queue.push([name, ...args])
const goLive = () => {
    if (ready || !window.flutter_inappwebview?.callHandler) return
    ready = true
    for (const m of queue.splice(0)) send(...m)
}
window.addEventListener('flutterInAppWebViewPlatformReady', goLive)
goLive()

const text = x => !x ? '' : typeof x === 'string' ? x : String(Object.values(x)[0] ?? '')
const flatten = (toc, depth = 0, out = []) => {
    for (const t of toc ?? []) {
        if (t.href != null) out.push({ label: text(t.label).trim() || 'Untitled', href: t.href, depth })
        flatten(t.subitems, depth + 1, out)
    }
    return out
}
const fail = e => { console.error(e); send('bookError', String(e?.message ?? e)) }

// One press can arrive twice (from the page and from the app), so ignore the echo.
let lastTurn = 0
const turn = fn => {
    const now = performance.now()
    if (now - lastTurn < 120) return
    lastTurn = now
    fn()
}
const onKey = e => {
    const k = e.key
    if (['ArrowRight', 'PageDown', ' '].includes(k)) { e.preventDefault(); window.BR.next() }
    else if (['ArrowLeft', 'PageUp'].includes(k)) { e.preventDefault(); window.BR.prev() }
}
document.addEventListener('keydown', onKey)

const setPageColors = () => {
    document.documentElement.style.background = dark ? '#0B0B12' : '#ffffff'
    document.documentElement.classList.toggle('dark', dark)
}

async function openReflow(blob) {
    const view = document.createElement('foliate-view')
    document.body.append(view)
    const ext = { mobi: 'mobi', fb2: 'fb2', fbz: 'fb2.zip', cbz: 'cbz' }[kind] ?? 'epub'
    await view.open(new File([blob], `book.${ext}`))
    const { book, renderer } = view
    const fixed = view.isFixedLayout
    const css = () => `
        html { font-size: ${fontSize}px !important; color: ${dark ? '#e0e0e0' : '#1a1a1a'} !important; }
        html, body { background: ${dark ? '#0B0B12' : '#ffffff'} !important; }
        body { font-size: ${fontSize}px !important; line-height: 1.7; }
        ${dark ? '* { color: inherit !important; background-color: transparent !important; border-color: #333 !important; }' : ''}
        a:any-link { color: ${dark ? '#bb86fc' : '#6200ee'} !important; }
        pre, code { white-space: pre-wrap !important; overflow-wrap: anywhere; }
        img, svg { max-width: 100%; }`
    const restyle = () => { setPageColors(); renderer.setStyles?.(css()) }
    if (!fixed) {
        renderer.setAttribute('flow', 'paginated')
        renderer.setAttribute('margin', '56px')
        renderer.setAttribute('gap', '6%')
        renderer.setAttribute('max-inline-size', '720px')
    }
    restyle()

    view.addEventListener('relocate', ({ detail }) => send('bookProgress', {
        location: detail.cfi ?? '',
        fraction: detail.fraction ?? 0,
        label: text(detail.tocItem?.label).trim(),
    }))
    view.addEventListener('external-link', e => e.preventDefault())
    view.addEventListener('load', ({ detail: { doc } }) => {
        doc.addEventListener('keydown', onKey)
        doc.addEventListener('click', e => {
            if (e.target.closest?.('a') || String(doc.getSelection?.() ?? '')) return
            // The page sits inside a wide scrolling frame: turn the click into a window position.
            const frame = doc.defaultView.frameElement.getBoundingClientRect()
            const x = (frame.left + e.clientX * (frame.width / doc.defaultView.innerWidth)) / innerWidth
            if (x < 0.25) window.BR.prev()
            else if (x > 0.75) window.BR.next()
            else send('toggleBar')
        })
        doc.addEventListener('wheel', onWheel, { passive: false })
    })
    let wheelAt = 0
    const onWheel = e => {
        e.preventDefault()
        const now = performance.now()
        if (now - wheelAt < 300 || Math.abs(e.deltaY) < 4) return
        wheelAt = now
        if (e.deltaY > 0) view.next()
        else view.prev()
    }
    document.addEventListener('wheel', onWheel, { passive: false })
    // Clicks beside the page (comics, wide windows)
    view.addEventListener('click', () => send('toggleBar'))

    window.BR = {
        next: () => turn(() => view.next()),
        prev: () => turn(() => view.prev()),
        goTo: href => view.goTo(href),
        setFont: px => { fontSize = px; restyle() },
        setDark: d => { dark = d; restyle() },
    }
    send('bookReady', { toc: flatten(book.toc), canResize: !fixed })
    const saved = q.get('at')
    await view.init({ lastLocation: saved || null, showTextStart: !saved && !fixed })
}

async function openPdf(url) {
    const pdfjs = await import('./pdf.min.mjs')
    pdfjs.GlobalWorkerOptions.workerSrc = './pdf.worker.min.mjs'
    const pdf = await pdfjs.getDocument({
        url, isEvalSupported: false, enableXfa: false,
        cMapUrl: './cmaps/', cMapPacked: true, standardFontDataUrl: './standard_fonts/',
    }).promise
    const box = document.createElement('div')
    box.id = 'pdf'
    document.body.append(box)
    const first = (await pdf.getPage(1)).getViewport({ scale: 1 })
    let zoom = 1
    const widthOf = () => Math.min(box.clientWidth - 16, 900) * zoom
    const pages = Array.from({ length: pdf.numPages }, (_, i) => {
        const el = document.createElement('div')
        el.className = 'page'
        el.dataset.n = i + 1
        box.append(el)
        return { el, ratio: first.height / first.width, task: null, drawn: 0 }
    })
    const layout = () => { const w = widthOf(); for (const p of pages) { p.el.style.width = `${w}px`; p.el.style.height = `${w * p.ratio}px` } }
    const draw = async i => {
        const p = pages[i]
        const w = widthOf()
        if (p.drawn === w) return
        p.drawn = w
        p.task?.cancel()
        const page = await pdf.getPage(i + 1)
        if (p.drawn !== w) return
        const base = page.getViewport({ scale: 1 })
        p.ratio = base.height / base.width
        p.el.style.height = `${w * p.ratio}px`
        const dpr = Math.min(devicePixelRatio || 1, 2)
        const vp = page.getViewport({ scale: w / base.width * dpr })
        const canvas = document.createElement('canvas')
        canvas.width = vp.width
        canvas.height = vp.height
        p.task = page.render({ canvasContext: canvas.getContext('2d'), viewport: vp })
        try { await p.task.promise; if (p.drawn === w) p.el.replaceChildren(canvas) }
        catch (e) { if (e?.name !== 'RenderingCancelledException') { p.drawn = 0; console.error(e) } }
    }
    const clear = i => { const p = pages[i]; p.task?.cancel(); p.drawn = 0; p.el.replaceChildren() }
    // Only pages near the screen are kept in memory.
    const seen = new IntersectionObserver(es => {
        for (const e of es) { const i = e.target.dataset.n - 1; if (e.isIntersecting) draw(i); else clear(i) }
    }, { root: box, rootMargin: '150% 0px' })
    const current = () => {
        const y = box.scrollTop + box.clientHeight / 3
        let lo = 0, hi = pages.length - 1
        while (lo < hi) { const m = (lo + hi + 1) >> 1; if (pages[m].el.offsetTop <= y) lo = m; else hi = m - 1 }
        return lo
    }
    const show = i => { box.scrollTop = pages[Math.max(0, Math.min(pages.length - 1, i))].el.offsetTop - 8 }
    const report = () => {
        const i = current()
        send('bookProgress', {
            location: `page:${i + 1}`,
            fraction: pages.length > 1 ? i / (pages.length - 1) : 1,
            label: `Page ${i + 1} of ${pages.length}`,
        })
    }
    let t
    box.addEventListener('scroll', () => { clearTimeout(t); t = setTimeout(report, 200) })
    box.addEventListener('click', () => send('toggleBar'))
    const relayout = () => { const i = current(); layout(); show(i); pages.forEach((p, n) => { if (p.drawn) draw(n) }) }
    addEventListener('resize', relayout)

    let toc = []
    try {
        const walk = async (items, depth) => {
            for (const it of items ?? []) {
                let dest = it.dest
                if (typeof dest === 'string') dest = await pdf.getDestination(dest)
                if (dest?.[0]) {
                    const n = typeof dest[0] === 'number' ? dest[0] : await pdf.getPageIndex(dest[0]).catch(() => null)
                    if (n != null) toc.push({ label: it.title || 'Untitled', href: `page:${n + 1}`, depth })
                }
                await walk(it.items, depth + 1)
            }
        }
        await walk(await pdf.getOutline(), 0)
    } catch (e) { console.error(e); toc = [] }

    const pageNo = s => Number(/^page:(\d+)$/.exec(s ?? '')?.[1] ?? 1) - 1
    window.BR = {
        next: () => turn(() => show(current() + 1)),
        prev: () => turn(() => show(current() - 1)),
        goTo: href => show(pageNo(href)),
        // PDFs have fixed text: the size buttons zoom the page instead.
        setFont: px => { zoom = Math.max(0.5, Math.min(3, px / 16)); relayout() },
        setDark: d => { dark = d; setPageColors() },
    }
    setPageColors()
    zoom = Math.max(0.5, Math.min(3, fontSize / 16))
    layout()
    show(pageNo(q.get('at')))
    for (const p of pages) seen.observe(p.el)
    send('bookReady', { toc, canResize: true })
    report()
}

window.BR = { next() {}, prev() {}, goTo() {}, setFont() {}, setDark() {} }
setPageColors()
;(async () => {
    const url = `./file/${q.get('t')}`
    if (kind === 'pdf') return openPdf(url)
    const res = await fetch(url)
    if (!res.ok) throw new Error(`Could not read the book file (${res.status})`)
    await openReflow(await res.blob())
})().catch(fail)
