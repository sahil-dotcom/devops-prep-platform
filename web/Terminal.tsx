import { useEffect, useRef } from 'react'
import { Terminal as XTerm } from '@xterm/xterm'
import { FitAddon } from '@xterm/addon-fit'
import '@xterm/xterm/css/xterm.css'

/** The sandbox shell for one Attempt. Text frames starting with \x01 are control frames (resize). */
export function Terminal({ attemptId }: { attemptId: number }) {
  const el = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const term = new XTerm({ cursorBlink: true, fontSize: 14, convertEol: false })
    const fit = new FitAddon()
    term.loadAddon(fit)
    term.open(el.current!)
    const ws = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/api/attempts/${attemptId}/terminal`)
    ws.binaryType = 'arraybuffer'
    const sendSize = () => { fit.fit(); if (ws.readyState === WebSocket.OPEN) ws.send('\x01' + JSON.stringify({ cols: term.cols, rows: term.rows })) }
    ws.onopen = () => { sendSize(); term.focus() }
    ws.onmessage = (e) => term.write(new Uint8Array(e.data as ArrayBuffer))
    ws.onclose = (e) => term.write(`\r\n\x1b[2m[terminal closed${e.reason ? `: ${e.reason}` : ''}]\x1b[0m\r\n`)
    const input = term.onData((d) => ws.readyState === WebSocket.OPEN && ws.send(d))
    const observer = new ResizeObserver(sendSize)
    observer.observe(el.current!)
    return () => { observer.disconnect(); input.dispose(); ws.close(); term.dispose() }
  }, [attemptId])
  return <div ref={el} style={{ height: '100%', background: '#000', padding: 4 }} aria-label="Sandbox terminal" />
}
