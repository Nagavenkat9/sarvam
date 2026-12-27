import { useEffect, useRef, useState } from 'react'
import { Phone, PhoneOff, Volume2, VolumeX, Wallet } from 'lucide-react'

// Local synthetic ringtone; never sends audio or calls a service.
export function IncomingCall({ onAnswer, onDecline }: { onAnswer: () => void; onDecline: () => void }) {
  const [sound, setSound] = useState(false)
  const [error, setError] = useState('')
  const audio = useRef<AudioContext | null>(null)
  const generation = useRef(0)
  useEffect(() => {
    return () => { generation.current++; const ctx = audio.current; audio.current = null; if (ctx && ctx.state !== 'closed') void ctx.close().catch(() => {}) }
  }, [])
  useEffect(() => {
    if (!sound) return
    const ctx = audio.current
    if (!ctx) return
    function ring() {
      if (!ctx || ctx.state !== 'running') return
      for (const offset of [0, .28]) {
        const oscillator = ctx.createOscillator()
        const gain = ctx.createGain()
        const start = ctx.currentTime + offset
        oscillator.frequency.value = 440
        oscillator.type = 'sine'
        gain.gain.setValueAtTime(0, start)
        gain.gain.linearRampToValueAtTime(.055, start + .025)
        gain.gain.linearRampToValueAtTime(0, start + .2)
        oscillator.connect(gain).connect(ctx.destination)
        oscillator.start(start); oscillator.stop(start + .21)
        oscillator.onended = () => { oscillator.disconnect(); gain.disconnect() }
      }
    }
    ring()
    const timer = window.setInterval(ring, 1800)
    return () => window.clearInterval(timer)
  }, [sound])
  async function toggleSound() {
    const token = ++generation.current
    if (sound) { setSound(false); const ctx = audio.current; audio.current = null; if (ctx) void ctx.close().catch(() => {}); return }
    try {
      const ctx = audio.current ?? new AudioContext()
      audio.current = ctx
      await ctx.resume()
      if (generation.current !== token) return
      setSound(true); setError('')
    } catch { if (generation.current === token) setError('Sound unavailable. You can still answer the call.') }
  }
  return <div className="incoming-stage"><div className="incoming-phone">
    <div className="incoming-top"><span>DEC 2027</span><span>SIMULATED CALL</span></div>
    <p className="incoming-kicker" role="status">Incoming call…</p>
    <div className="caller-avatar"><Wallet size={48} strokeWidth={1.4} aria-hidden="true" /></div>
    <h1>Future You</h1><p className="caller-subtitle">Calling from your financial future</p>
    <div className="ring-wave" aria-hidden="true">{[12,25,40,24,58,34,48,20,12].map((height,i)=><i key={i} style={{height,animationDelay: `${i*90}ms`}} />)}</div>
    <button className="secondary-button sound-toggle" onClick={()=>void toggleSound()} aria-pressed={sound}>{sound?<Volume2 size={18}/>:<VolumeX size={18}/>} {sound?'Mute ringtone':'Enable ringtone'}</button>
    {error&&<p role="status" className="quiet-note">{error}</p>}
    <div className="call-controls"><button onClick={onDecline} className="call-control decline"><span><PhoneOff size={28} aria-hidden="true"/></span>Decline</button><button onClick={onAnswer} className="call-control accept"><span><Phone size={28} aria-hidden="true"/></span>Answer</button></div>
    <p className="phone-caption">Fictional scenario · no actual phone call</p>
  </div></div>
}
