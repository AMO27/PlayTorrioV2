import { build } from 'esbuild'
import { readFile } from 'node:fs/promises'
await build({
    entryPoints: ['src/reader.js'], outfile: process.argv[2] + '/reader.js', bundle: true, format: 'iife', minify: true,
    target: ['safari15', 'chrome100'], external: ['./pdf.min.mjs'], legalComments: 'none',
    banner: { js: '/* foliate-js 1.0.1 (MIT, John Factotum) + PlayTorrio glue. Source: tool/book_reader */' },
    plugins: [{ name: 'old-safari', setup(b) {
        // Lookbehind is a syntax error before Safari 16.4 and would stop the whole file from loading.
        b.onLoad({ filter: /foliate-js\/paginator\.js$/ }, async a => {
            const src = await readFile(a.path, 'utf8')
            const out = src.replace("/(?<=[{\\s;])-epub-/gi, ''", "/([{\\s;])-epub-/gi, '$1'")
            if (out === src) throw new Error('lookbehind patch did not apply')
            // The page margins keep the first theme's color unless they follow ours.
            const out2 = out.replace('column.style.background = background', "column.style.background = 'var(--bg)'")
            if (out2 === out) throw new Error('margin color patch did not apply')
            return { contents: out2, loader: 'js' }
        })
        // Books with one big section cached it before the chapter markers were added,
        // so the table of contents led nowhere.
        b.onLoad({ filter: /foliate-js\/mobi\.js$/ }, async a => {
            const src = await readFile(a.path, 'utf8')
            const at = '.sort((a, b) => a.number - b.number)\n'
            if (src.split(at).length !== 2) throw new Error('mobi patch did not apply')
            return { contents: src.replace(at, at + '        this.#textCache.clear()\n'), loader: 'js' }
        })
    } }],
})
