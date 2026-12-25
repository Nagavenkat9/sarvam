import type { Classification, Direction, Language, Persona, Tone } from "../api/types";

export const LANGUAGE_LABELS: Record<Language, string> = {
  hinglish: "Hinglish",
  hindi: "हिंदी",
  telugu: "తెలుగు",
  english: "English",
  tamil: "தமிழ்",
};

export const LANGUAGE_HINTS: Record<Language, string> = {
  hinglish: "Hindi + English, Roman script",
  hindi: "Devanagari",
  telugu: "Telugu script",
  english: "Indian English",
  tamil: "Tamil script · conditional",
};

export const TONE_LABELS: Record<Tone, { label: string; hint: string }> = {
  gentle: { label: "Gentle", hint: "Warm and supportive, zero pressure" },
  playful: { label: "Playful", hint: "Light teasing, never humiliation" },
};

export const PERSONA_LABELS: Record<Persona, { label: string; hint: string }> = {
  future_you: { label: "Future You", hint: "December 2027, slightly wiser" },
  ca_uncle: { label: "Furious CA Uncle", hint: "Preset voice · asks for every receipt" },
  disappointed_dad: { label: "Disappointed Dad", hint: "Preset voice · the long sigh" },
};

export const CLASSIFICATION_LABELS: Record<Language, Record<Classification, string>> = {
  english: {
    essential: "Essential",
    planned: "Planned",
    discretionary: "Discretionary",
    impulse: "Impulse",
    uncertain: "Not sure",
  },
  hinglish: {
    essential: "Essential",
    planned: "Planned",
    discretionary: "Discretionary",
    impulse: "Impulse",
    uncertain: "Pata nahi",
  },
  hindi: {
    essential: "ज़रूरी",
    planned: "प्लान किया",
    discretionary: "विवेकाधीन",
    impulse: "इंपल्स",
    uncertain: "पता नहीं",
  },
  telugu: {
    essential: "అవసరం",
    planned: "ప్లాన్ చేసినది",
    discretionary: "ఇష్టారాజ్యం",
    impulse: "ఇంపల్స్",
    uncertain: "తెలియదు",
  },
  tamil: {
    essential: "அத்தியாவசியம்",
    planned: "திட்டமிட்டது",
    discretionary: "விருப்பத்தேர்வு",
    impulse: "உணர்ச்சிவசம்",
    uncertain: "உறுதியில்லை",
  },
};

export const CLASSIFICATION_HINTS: Record<Classification, string> = {
  essential: "Needed to live or work",
  planned: "Decided in advance",
  discretionary: "Optional, not planned as a treat",
  impulse: "You confirm it was unplanned in the moment",
  uncertain: "Not sure — won't be counted",
};

export const DIRECTION_LABELS: Record<Direction, string> = {
  debit: "Debit",
  credit: "Credit",
  refund: "Refund",
  transfer: "Transfer",
  unknown: "Unknown",
};
