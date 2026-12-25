import { useEffect, useRef, useState } from 'react'

export function VoiceRecorder({ purpose = 'reference' }: { purpose?: 'reference' | 'reply' }) {
  const [consent, setConsent] = useState(false)
  const [status, setStatus] = useState<'idle' | 'requesting' | 'recording' | 'stopping' | 'ready'>('idle')
  const [seconds, setSeconds] = useState(0)
  const [url, setUrl] = useState('')
  const [error, setError] = useState('')
  const recorder = useRef<MediaRecorder | null>(null)
  const stream = useRef<MediaStream | null>(null)
  const timer = useRef<ReturnType<typeof setInterval> | null>(null)
  const timeout = useRef<ReturnType<typeof setTimeout> | null>(null)
  const objectUrl = useRef('')
  const generation = useRef(0)
  const started = useRef(0)

  function clearTimers() {
    if (timer.current !== null) clearInterval(timer.current)
    if (timeout.current !== null) clearTimeout(timeout.current)
    timer.current = null
    timeout.current = null
  }
  function release() {
    clearTimers()
    stream.current?.getTracks().forEach(track => track.stop())
    stream.current = null
  }
  function discard() {
    generation.current += 1
    const current = recorder.current
    recorder.current = null
    if (current && current.state !== 'inactive') current.stop()
    release()
    if (objectUrl.current) URL.revokeObjectURL(objectUrl.current)
    objectUrl.current = ''
  }
  useEffect(() => {
    return () => {
      generation.current += 1
      const current = recorder.current
      recorder.current = null
      if (current && current.state !== 'inactive') current.stop()
      if (timer.current !== null) clearInterval(timer.current)
      if (timeout.current !== null) clearTimeout(timeout.current)
      stream.current?.getTracks().forEach(track => track.stop())
      if (objectUrl.current) URL.revokeObjectURL(objectUrl.current)
    }
  }, [])
  function reset() {
    discard(); setUrl(''); setSeconds(0); setStatus('idle'); setError('')
  }
  function stop() {
    if (recorder.current?.state === 'recording') {
      clearTimers(); setStatus('stopping'); recorder.current.stop()
    }
  }
  async function start() {
    if (!consent || status === 'requesting' || status === 'recording' || status === 'stopping') return
    reset()
    if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === 'undefined') {
      setError('Recording is unavailable. Use localhost or HTTPS in a supported browser, or continue with a preset voice.'); return
    }
    const id = generation.current
    setStatus('requesting')
    try {
      const media = await navigator.mediaDevices.getUserMedia({ audio: true })
      if (id !== generation.current) { media.getTracks().forEach(track => track.stop()); return }
      stream.current = media
      const mime = ['audio/webm;codecs=opus', 'audio/mp4', 'audio/webm', 'audio/ogg;codecs=opus'].find(type => MediaRecorder.isTypeSupported(type))
      const current = mime ? new MediaRecorder(media, { mimeType: mime }) : new MediaRecorder(media)
      recorder.current = current
      const chunks: Blob[] = []
      current.ondataavailable = event => { if (event.data.size) chunks.push(event.data) }
      current.onerror = () => {
        if (id !== generation.current) return
        discard(); setStatus('idle'); setError('Recording failed. Try again or continue with a preset voice.')
      }
      current.onstop = () => {
        if (id !== generation.current) return
        release(); recorder.current = null
        const elapsed = Math.min(15, Math.round((performance.now() - started.current) / 1000))
        setSeconds(elapsed)
        const blob = new Blob(chunks, { type: current.mimeType || chunks[0]?.type || '' })
        if (!blob.size) { setStatus('idle'); setError('No audio was captured. Try again.'); return }
        const next = URL.createObjectURL(blob)
        objectUrl.current = next; setUrl(next); setStatus('ready')
      }
      current.start()
      started.current = performance.now()
      setStatus('recording')
      timer.current = setInterval(() => setSeconds(Math.min(15, Math.floor((performance.now() - started.current) / 1000))), 250)
      timeout.current = setTimeout(() => {
        if (id === generation.current && current.state === 'recording') {
          clearTimers(); setStatus('stopping'); current.stop()
        }
      }, 15000)
    } catch (err) {
      if (id !== generation.current) return
      discard(); setStatus('idle')
      setError(err instanceof DOMException && err.name === 'NotAllowedError' ? 'Microphone permission denied. Allow access in browser settings or use a preset voice.' : 'Could not access the microphone. Check your device or use a preset voice.')
    }
  }
  return <div className="voice-recorder">
    <h3>{purpose === 'reply' ? 'Record your defence' : 'Try your microphone'}</h3>
    <p className="quiet-note">{purpose === 'reply' ? 'Record up to 15 seconds and listen back. No transcription yet: type your explanation below if you want it included. Audio stays in this browser and is discarded when you advance.' : 'Local recording test only. Record your own voice for 10–15 seconds. No upload, cloning or AI synthesis takes place. The clip is discarded when you leave setup.'}</p>
    <label className="include-row"><input type="checkbox" checked={consent} onChange={e=>{setConsent(e.target.checked); if(!e.target.checked) reset()}}/> I consent to recording my own voice for this local preview.</label>
    <div className="record-meter" role="progressbar" aria-label="Recording duration" aria-valuemin={0} aria-valuemax={15} aria-valuenow={seconds}><span style={{width: `${seconds / 15 * 100}%`}} /></div>
    <p role="status">{status === 'requesting' ? 'Waiting for microphone permission…' : status === 'recording' ? 'Recording… ' + seconds + ' / 15 seconds' : status === 'stopping' ? 'Finishing recording…' : status === 'ready' ? 'Recorded approximately ' + seconds + ' seconds.' : 'Microphone inactive'}</p>
    <div className="demo-actions">
      <button type="button" className="secondary-button" disabled={!consent || status === 'requesting' || status === 'recording' || status === 'stopping'} onClick={()=>void start()}>{status === 'ready' ? 'Record again' : 'Start recording'}</button>
      {status === 'recording' && <button type="button" className="secondary-button" onClick={stop}>Stop</button>}
      {status !== 'idle' && <button type="button" className="secondary-button" onClick={reset}>Discard / cancel</button>}
    </div>
    {url && <audio controls src={url} aria-label="Play local voice recording" />}
    {purpose === 'reference' && status === 'ready' && seconds < 10 && <p className="quiet-note">For a future cloning reference, aim for at least 10 seconds. This clip is not submitted.</p>}
    {error && <p className="demo-notice" role="alert">{error}</p>}
  </div>
}
