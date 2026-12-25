import { useEffect, useRef, useState } from 'react'
import { VoiceRecorder } from './VoiceRecorder'

export function CallAudio({ prompt }: { prompt: string }) {
  const [speaking, setSpeaking] = useState(false)
  const [error, setError] = useState('')
  const utterance = useRef<SpeechSynthesisUtterance | null>(null)
  function stop() {
    if ('speechSynthesis' in window) window.speechSynthesis.cancel()
    utterance.current = null
    setSpeaking(false)
  }
  useEffect(() => () => {
    if (utterance.current) {
      utterance.current.onend = null
      utterance.current.onerror = null
      window.speechSynthesis.cancel()
      utterance.current = null
    }
  }, [])
  function play() {
    if (!('speechSynthesis' in window) || typeof SpeechSynthesisUtterance === 'undefined') {
      setError('Browser speech playback is unavailable. Read the question above.'); return
    }
    stop(); setError('')
    const voice = window.speechSynthesis.getVoices().find(v => v.localService && v.lang.startsWith('en'))
    if (!voice) { setError('No local English voice is available. Read the question above.'); return }
    const speech = new SpeechSynthesisUtterance(prompt)
    speech.voice = voice; speech.lang = voice.lang; speech.rate = 0.95
    utterance.current = speech
    speech.onend = () => { if (utterance.current === speech) { utterance.current = null; setSpeaking(false) } }
    speech.onerror = () => { if (utterance.current === speech) { utterance.current = null; setSpeaking(false); setError('Playback was interrupted. You can still read the question.') } }
    setSpeaking(true)
    window.speechSynthesis.speak(speech)
  }
  return <div className="call-audio">
    <div className="call-audio-heading"><strong>Future You · local audio preview</strong><span role="status">{speaking ? 'Speaking' : 'Ready'}</span></div>
    <div className={'call-wave ' + (speaking ? 'is-speaking' : '')} aria-hidden="true">{[12,25,38,20,42,30,48,21,33,15,26,12].map((height,i)=><span key={i} style={{height,animationDelay:`${i*70}ms`}} />)}</div>
    <div className="demo-actions"><button type="button" className="secondary-button" disabled={speaking} onClick={play}>Play question</button><button type="button" className="secondary-button" disabled={!speaking} onClick={stop}>Stop playback</button></div>
    <p className="quiet-note">Uses a local English browser voice when available, not Sarvam or your cloned voice. Waveform is illustrative. Stop playback before recording.</p>
    {error && <p role="alert" className="demo-notice">{error}</p>}
    <VoiceRecorder purpose="reply" />
  </div>
}
