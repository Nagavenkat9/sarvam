// Deterministic, localized dialogue templates (the documented fallback when no
// verified dialogue provider is configured). Every question is built from the
// active confirmed transaction only: amount, merchant and date. No motive,
// product or judgement is ever invented. Tone (gentle / playful) changes the
// wording; protected facts (amount, merchant, date) are never translated.

use crate::money::format_paise;
use crate::types::{Classification, Language, Tone};

pub struct LanguagePack {
    pub months: &'static [&'static str; 12],
    pub question_gentle: &'static str,
    pub question_gentle_no_date: &'static str,
    pub question_playful: &'static str,
    pub question_playful_no_date: &'static str,
    /// Order: essential, planned, discretionary, impulse, uncertain.
    pub feedback_gentle: [&'static str; 5],
    pub feedback_playful: [&'static str; 5],
    pub classification_names: [&'static str; 5],
    pub skip: &'static str,
    pub end: &'static str,
    pub completed: &'static str,
    pub neutral: &'static str,
    pub hangup: &'static str,
    pub assessment_prism: &'static str,
    pub assessment_rubric: &'static str,
    pub assessment_unknown: &'static str,
    pub habit_options: &'static [&'static str],
    pub export_roast: &'static str,
}

const MONTHS_EN: [&str; 12] = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
];
const MONTHS_HI: [&str; 12] = [
    "जनवरी",
    "फ़रवरी",
    "मार्च",
    "अप्रैल",
    "मई",
    "जून",
    "जुलाई",
    "अगस्त",
    "सितंबर",
    "अक्टूबर",
    "नवंबर",
    "दिसंबर",
];
const MONTHS_TE: [&str; 12] = [
    "జనవరి",
    "ఫిబ్రవరి",
    "మార్చి",
    "ఏప్రిల్",
    "మే",
    "జూన్",
    "జులై",
    "ఆగస్టు",
    "సెప్టెంబర్",
    "అక్టోబర్",
    "నవంబర్",
    "డిసెంబర్",
];
const MONTHS_TA: [&str; 12] = [
    "ஜனவரி",
    "பிப்ரவரி",
    "மார்ச்",
    "ஏப்ரல்",
    "மே",
    "ஜூன்",
    "ஜூலை",
    "ஆகஸ்ட்",
    "செப்டம்பர்",
    "அக்டோபர்",
    "நவம்பர்",
    "டிசம்பர்",
];

const ENGLISH: LanguagePack = LanguagePack {
    months: &MONTHS_EN,
    question_gentle: "{amount} at {merchant} on {date}. No judgement here — was that a planned purchase or an impulse?",
    question_gentle_no_date: "{amount} at {merchant} (date not shown on the statement). No judgement here — was that a planned purchase or an impulse?",
    question_playful: "{amount} at {merchant} on {date}. Was that a planned purchase or an impulse?",
    question_playful_no_date: "{amount} at {merchant} (date not shown on the statement). Was that a planned purchase or an impulse?",
    feedback_gentle: [
        "Essential spending is valid. No strikes for this one — let's keep it out of the cuts.",
        "Planned is fine. Intentional spending is not the problem.",
        "Discretionary, noted. Not a crime — just worth watching.",
        "You called it an impulse. Thank you for being honest — let's turn it into a plan.",
        "Uncertain is a valid answer. We won't count it against you.",
    ],
    feedback_playful: [
        "Essential? Fair enough — Future You respects a necessary purchase. No strikes.",
        "Planned and paid for? Look at you being organised. No strikes.",
        "Discretionary, noted. Not a crime — just worth watching.",
        "You called it an impulse. That's the honest answer — now let's turn it into a plan.",
        "Uncertain is a valid answer. We won't count it against you.",
    ],
    classification_names: ["essential", "planned", "discretionary", "impulse", "uncertain"],
    skip: "Skipped. No classification recorded for this one.",
    end: "Call ended. Your summary is ready whenever you are.",
    completed: "That's all. Let's look at your 2027 summary.",
    neutral: "No transactions were selected for discussion, so there is nothing to challenge. Here is your neutral summary.",
    hangup: "Two confirmed impulses — Future You is dramatically hanging up. Your summary is still yours to rewrite.",
    assessment_prism: "Illustrative read from Sarvam Prism: this sounds {label} (confidence {pct}%). Your own classification still drives the totals.",
    assessment_rubric: "Illustrative read from the local rubric: the words you used sound {label}. Your own classification still drives the totals.",
    assessment_unknown: "No clear signal in the wording — treated as uncertain. Your own classification still drives the totals.",
    habit_options: &[
        "Set a weekly cap for food delivery",
        "Wait 10 minutes before any late-night order",
        "Move a fixed amount to savings on payday",
        "Cancel one unused subscription this month",
    ],
    export_roast: "{amount} at {merchant} on {date}. You called it an impulse. Let's rewrite 2027.",
};

const HINGLISH: LanguagePack = LanguagePack {
    months: &MONTHS_EN,
    question_gentle: "{amount}, {merchant} par, {date} ko. Koi judgement nahi — yeh planned purchase tha ya impulse?",
    question_gentle_no_date: "{amount}, {merchant} par (date statement mein nahi hai). Koi judgement nahi — yeh planned purchase tha ya impulse?",
    question_playful: "{amount}, {merchant} par, {date} ko. Yeh planned purchase tha ya impulse?",
    question_playful_no_date: "{amount}, {merchant} par (date statement mein nahi hai). Yeh planned purchase tha ya impulse?",
    feedback_gentle: [
        "Essential spending bilkul valid hai. Is par koi strike nahi — isse cuts mein nahi rakhenge.",
        "Planned hai toh theek hai. Soch-samajh kar kharch karna problem nahi hai.",
        "Discretionary, noted. Koi crime nahi — bas dhyan dene layak hai.",
        "Aapne isse impulse kaha. Honest jawab ke liye shukriya — chaliye isse ek plan banate hain.",
        "Uncertain bhi ek valid jawab hai. Hum isse aapke against nahi ginenge.",
    ],
    feedback_playful: [
        "Essential? Sahi hai — Future You ko zaroori kharch se koi problem nahi. Koi strike nahi.",
        "Planned aur paid? Wah, aap toh organised nikle. Koi strike nahi.",
        "Discretionary, noted. Koi crime nahi — bas dhyan dene layak hai.",
        "Aapne isse impulse kaha. Yeh honest jawab hai — ab isse ek plan banate hain.",
        "Uncertain bhi ek valid jawab hai. Hum isse aapke against nahi ginenge.",
    ],
    classification_names: ["essential", "planned", "discretionary", "impulse", "uncertain"],
    skip: "Skip kiya. Iske liye koi classification record nahi hua.",
    end: "Call end. Aapka summary jab chahein dekh sakte hain.",
    completed: "Bas, itna hi. Chaliye aapka 2027 summary dekhte hain.",
    neutral: "Discussion ke liye koi transaction select nahi hua, isliye challenge karne ke liye kuch nahi hai. Yeh aapka neutral summary hai.",
    hangup: "Do confirmed impulses — Future You ne dramatically phone rakh diya. Aapka summary phir bhi aapka hai, rewrite kar sakte hain.",
    assessment_prism: "Sarvam Prism ka illustrative read: yeh {label} lagta hai (confidence {pct}%). Totals aapki apni classification se bante hain.",
    assessment_rubric: "Local rubric ka illustrative read: aapke shabdon se yeh {label} lagta hai. Totals aapki apni classification se bante hain.",
    assessment_unknown: "Shabdon mein clear signal nahi mila — uncertain maana gaya. Totals aapki apni classification se bante hain.",
    habit_options: &[
        "Food delivery ke liye weekly cap set karein",
        "Late-night order se pehle 10 minute rukein",
        "Payday par fixed amount savings mein daalein",
        "Is mahine ek unused subscription cancel karein",
    ],
    export_roast: "{amount}, {merchant} par, {date} ko. Aapne isse impulse kaha. Chaliye 2027 rewrite karte hain.",
};

const HINDI: LanguagePack = LanguagePack {
    months: &MONTHS_HI,
    question_gentle: "{amount}, {merchant} पर, {date} को। कोई जजमेंट नहीं — क्या वह planned purchase था या impulse?",
    question_gentle_no_date: "{amount}, {merchant} पर (तारीख़ स्टेटमेंट में नहीं है)। कोई जजमेंट नहीं — क्या वह planned purchase था या impulse?",
    question_playful: "{amount}, {merchant} पर, {date} को। क्या वह planned purchase था या impulse?",
    question_playful_no_date: "{amount}, {merchant} पर (तारीख़ स्टेटमेंट में नहीं है)। क्या वह planned purchase था या impulse?",
    feedback_gentle: [
        "ज़रूरी खर्च बिल्कुल जायज़ है। इस पर कोई स्ट्राइक नहीं — इसे कटौती में नहीं रखेंगे।",
        "प्लान किया हुआ खर्च ठीक है। सोच-समझकर खर्च करना समस्या नहीं है।",
        "विवेकाधीन खर्च, नोट किया। कोई अपराध नहीं — बस ध्यान देने लायक है।",
        "आपने इसे इंपल्स कहा। ईमानदारी के लिए धन्यवाद — अब इसे एक प्लान में बदलते हैं।",
        "अनिश्चित भी एक वैध जवाब है। हम इसे आपके खिलाफ़ नहीं गिनेंगे।",
    ],
    feedback_playful: [
        "ज़रूरी खर्च? बिल्कुल ठीक — Future You को ज़रूरी खर्च से कोई दिक्कत नहीं। कोई स्ट्राइक नहीं।",
        "प्लान किया और भुगतान किया? वाह, आप तो organised निकले। कोई स्ट्राइक नहीं।",
        "विवेकाधीन खर्च, नोट किया। कोई अपराध नहीं — बस ध्यान देने लायक है।",
        "आपने इसे इंपल्स कहा। यह ईमानदार जवाब है — अब इसे एक प्लान में बदलते हैं।",
        "अनिश्चित भी एक वैध जवाब है। हम इसे आपके खिलाफ़ नहीं गिनेंगे।",
    ],
    classification_names: ["ज़रूरी", "प्लान किया", "विवेकाधीन", "इंपल्स", "अनिश्चित"],
    skip: "छोड़ दिया। इसके लिए कोई वर्गीकरण दर्ज नहीं हुआ।",
    end: "कॉल समाप्त। आपका सारांश जब चाहें देख सकते हैं।",
    completed: "बस, इतना ही। चलिए आपका 2027 सारांश देखते हैं।",
    neutral: "चर्चा के लिए कोई लेन-देन नहीं चुना गया, इसलिए चुनौती देने के लिए कुछ नहीं है। यह आपका तटस्थ सारांश है।",
    hangup: "दो confirmed impulses — Future You ने नाटकीय ढंग से फ़ोन रख दिया। आपका सारांश फिर भी आपका है, इसे rewrite कर सकते हैं।",
    assessment_prism: "Sarvam Prism का illustrative read: यह {label} लगता है (confidence {pct}%)। टोटल आपकी अपनी classification से बनते हैं।",
    assessment_rubric: "लोकल rubric का illustrative read: आपके शब्दों से यह {label} लगता है। टोटल आपकी अपनी classification से बनते हैं।",
    assessment_unknown: "शब्दों में साफ़ संकेत नहीं मिला — अनिश्चित माना गया। टोटल आपकी अपनी classification से बनते हैं।",
    habit_options: &[
        "फ़ूड डिलीवरी के लिए साप्ताहिक सीमा तय करें",
        "लेट-नाइट ऑर्डर से पहले 10 मिनट रुकें",
        "पेडे पर तय रकम बचत में डालें",
        "इस महीने एक अनुपयोगी सब्सक्रिप्शन बंद करें",
    ],
    export_roast: "{amount}, {merchant} पर, {date} को। आपने इसे इंपल्स कहा। चलिए 2027 rewrite करते हैं।",
};

const TELUGU: LanguagePack = LanguagePack {
    months: &MONTHS_TE,
    question_gentle: "{amount}, {merchant} వద్ద, {date}న. ఎలాంటి తీర్పూ లేదు — అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?",
    question_gentle_no_date: "{amount}, {merchant} వద్ద (తేదీ స్టేట్‌మెంట్‌లో లేదు). ఎలాంటి తీర్పూ లేదు — అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?",
    question_playful: "{amount}, {merchant} వద్ద, {date}న. అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?",
    question_playful_no_date: "{amount}, {merchant} వద్ద (తేదీ స్టేట్‌మెంట్‌లో లేదు). అది ప్లాన్ చేసిన కొనుగోలా లేదా ఇంపల్స్ కొనుగోలా?",
    feedback_gentle: [
        "అవసరమైన ఖర్చు సరైనదే. దీనికి స్ట్రైక్ లేదు — దీన్ని తగ్గింపుల్లో చేర్చము.",
        "ప్లాన్ చేసిన ఖర్చు సరే. ఆలోచించి ఖర్చు చేయడం సమస్య కాదు.",
        "ఇష్టారాజ్య ఖర్చు, నోట్ చేశాను. నేరం కాదు — కొంచెం గమనించదగ్గది.",
        "మీరు దీన్ని ఇంపల్స్ అన్నారు. నిజాయితీకి ధన్యవాదాలు — ఇప్పుడు దీన్ని ఒక ప్లాన్‌గా మారుద్దాం.",
        "అనిశ్చితం కూడా సరైన జవాబే. దాన్ని మీకు వ్యతిరేకంగా లెక్కించము.",
    ],
    feedback_playful: [
        "అవసరమా? సరే — Future You కి అవసరమైన ఖర్చుతో సమస్య లేదు. స్ట్రైక్ లేదు.",
        "ప్లాన్ చేసి చెల్లించారా? మీరు organised అని తెలిసింది. స్ట్రైక్ లేదు.",
        "ఇష్టారాజ్య ఖర్చు, నోట్ చేశాను. నేరం కాదు — కొంచెం గమనించదగ్గది.",
        "మీరు దీన్ని ఇంపల్స్ అన్నారు. ఇది నిజాయితీ జవాబు — ఇప్పుడు దీన్ని ఒక ప్లాన్‌గా మారుద్దాం.",
        "అనిశ్చితం కూడా సరైన జవాబే. దాన్ని మీకు వ్యతిరేకంగా లెక్కించము.",
    ],
    classification_names: ["అవసరం", "ప్లాన్ చేసినది", "ఇష్టారాజ్యం", "ఇంపల్స్", "అనిశ్చితం"],
    skip: "స్కిప్ చేశారు. దీనికి ఎలాంటి వర్గీకరణ నమోదు కాలేదు.",
    end: "కాల్ ముగిసింది. మీ సారాంశం మీరు కావలసినప్పుడు సిద్ధంగా ఉంది.",
    completed: "అంతే. మీ 2027 సారాంశం చూద్దాం.",
    neutral: "చర్చ కోసం ఏ లావాదేవీలు ఎంచుకోలేదు, కాబట్టి సవాలు చేయడానికి ఏమీ లేదు. ఇది మీ తటస్థ సారాంశం.",
    hangup: "రెండు confirmed impulses — Future You నాటకీయంగా ఫోన్ పెట్టేశారు. మీ సారాంశం మీదే, దాన్ని rewrite చేసుకోవచ్చు.",
    assessment_prism: "Sarvam Prism యొక్క illustrative read: ఇది {label} లా అనిపిస్తోంది (confidence {pct}%). మొత్తాలు మీ స్వంత classification ప్రకారమే లెక్కిస్తాం.",
    assessment_rubric: "లోకల్ rubric యొక్క illustrative read: మీ మాటల ప్రకారం ఇది {label} లా అనిపిస్తోంది. మొత్తాలు మీ స్వంత classification ప్రకారమే లెక్కిస్తాం.",
    assessment_unknown: "మాటల్లో స్పష్టమైన సంకేతం లేదు — అనిశ్చితంగా తీసుకున్నాం. మొత్తాలు మీ స్వంత classification ప్రకారమే లెక్కిస్తాం.",
    habit_options: &[
        "ఫుడ్ డెలివరీకి వారానికి పరిమితి పెట్టండి",
        "లేట్-నైట్ ఆర్డర్ ముందు 10 నిమిషాలు ఆగండి",
        "పేడే రోజు ఒక నిర్దిష్ట మొత్తం పొదుపులో వేయండి",
        "ఈ నెలలో వాడని ఒక సబ్‌స్క్రిప్షన్ రద్దు చేయండి",
    ],
    export_roast: "{amount}, {merchant} వద్ద, {date}న. మీరు దీన్ని ఇంపల్స్ అన్నారు. 2027 ని rewrite చేద్దాం.",
};

const TAMIL: LanguagePack = LanguagePack {
    months: &MONTHS_TA,
    question_gentle: "{amount}, {merchant} இல், {date} அன்று. எந்தத் தீர்ப்பும் இல்லை — அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?",
    question_gentle_no_date: "{amount}, {merchant} இல் (தேதி அறிக்கையில் இல்லை). எந்தத் தீர்ப்பும் இல்லை — அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?",
    question_playful: "{amount}, {merchant} இல், {date} அன்று. அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?",
    question_playful_no_date: "{amount}, {merchant} இல் (தேதி அறிக்கையில் இல்லை). அது திட்டமிட்ட வாங்குதலா அல்லது உணர்ச்சிவசப்பட்ட வாங்குதலா?",
    feedback_gentle: [
        "அத்தியாவசிய செலவு நியாயமானது. இதற்கு ஸ்ட்ரைக் இல்லை — இதைக் குறைப்பில் சேர்க்க மாட்டோம்.",
        "திட்டமிட்ட செலவு பரவாயில்லை. யோசித்துச் செலவழிப்பது பிரச்சினை இல்லை.",
        "விருப்பத்தேர்வு செலவு, குறித்துக்கொண்டேன். குற்றம் இல்லை — கவனிக்க வேண்டியது மட்டுமே.",
        "இதை உணர்ச்சிவசப்பட்ட வாங்குதல் என்று சொன்னீர்கள். நேர்மைக்கு நன்றி — இப்போது அதை ஒரு திட்டமாக மாற்றுவோம்.",
        "உறுதியில்லை என்பதும் சரியான பதிலே. அதை உங்களுக்கு எதிராக எண்ண மாட்டோம்.",
    ],
    feedback_playful: [
        "அத்தியாவசியமா? சரி — Future You க்கு அவசியமான வாங்குதலில் பிரச்சினை இல்லை. ஸ்ட்ரைக் இல்லை.",
        "திட்டமிட்டு பணம் செலுத்தியதா? நீங்கள் ஒழுங்காக இருக்கிறீர்கள். ஸ்ட்ரைக் இல்லை.",
        "விருப்பத்தேர்வு செலவு, குறித்துக்கொண்டேன். குற்றம் இல்லை — கவனிக்க வேண்டியது மட்டுமே.",
        "இதை உணர்ச்சிவசப்பட்ட வாங்குதல் என்று சொன்னீர்கள். அதுவே நேர்மையான பதில் — இப்போது அதை ஒரு திட்டமாக மாற்றுவோம்.",
        "உறுதியில்லை என்பதும் சரியான பதிலே. அதை உங்களுக்கு எதிராக எண்ண மாட்டோம்.",
    ],
    classification_names: ["அத்தியாவசியம்", "திட்டமிட்டது", "விருப்பத்தேர்வு", "உணர்ச்சிவசம்", "உறுதியில்லை"],
    skip: "தவிர்க்கப்பட்டது. இதற்கு எந்த வகைப்பாடும் பதிவாகவில்லை.",
    end: "அழைப்பு முடிந்தது. உங்கள் சுருக்கம் எப்போது வேண்டுமானாலும் தயார்.",
    completed: "அவ்வளவுதான். உங்கள் 2027 சுருக்கத்தைப் பார்ப்போம்.",
    neutral: "விவாதத்திற்கு எந்த பரிவர்த்தனையும் தேர்ந்தெடுக்கப்படவில்லை, எனவே சவால் சொல்ல எதுவும் இல்லை. இது உங்கள் நடுநிலையான சுருக்கம்.",
    hangup: "இரண்டு confirmed impulses — Future You நாடகீயமாக இணைப்பைத் துண்டித்தார். உங்கள் சுருக்கம் இன்னும் உங்களுடையதே, அதை மாற்றிக்கொள்ளலாம்.",
    assessment_prism: "Sarvam Prism இன் விளக்கப் பார்வை: இது {label} போல் தெரிகிறது (confidence {pct}%). மொத்தங்கள் உங்கள் சொந்த classification அடிப்படையிலேயே கணக்கிடப்படும்.",
    assessment_rubric: "லோக்கல் rubric இன் விளக்கப் பார்வை: உங்கள் வார்த்தைகளின்படி இது {label} போல் தெரிகிறது. மொத்தங்கள் உங்கள் சொந்த classification அடிப்படையிலேயே கணக்கிடப்படும்.",
    assessment_unknown: "வார்த்தைகளில் தெளிவான சமிக்ஞை இல்லை — உறுதியில்லை எனக் கருதப்பட்டது. மொத்தங்கள் உங்கள் சொந்த classification அடிப்படையிலேயே கணக்கிடப்படும்.",
    habit_options: &[
        "உணவு டெலிவரிக்கு வாராந்திர வரம்பு வையுங்கள்",
        "இரவு நேர ஆர்டருக்கு முன் 10 நிமிடம் காத்திருங்கள்",
        "சம்பள நாளில் ஒரு நிலையான தொகையை சேமிப்பில் போடுங்கள்",
        "இந்த மாதம் பயன்படுத்தாத ஒரு சந்தாவை ரத்து செய்யுங்கள்",
    ],
    export_roast: "{amount}, {merchant} இல், {date} அன்று. இதை உணர்ச்சிவசப்பட்ட வாங்குதல் என்று சொன்னீர்கள். 2027 ஐ மாற்றுவோம்.",
};

pub fn get_pack(language: Language) -> &'static LanguagePack {
    match language {
        Language::English => &ENGLISH,
        Language::Hinglish => &HINGLISH,
        Language::Hindi => &HINDI,
        Language::Telugu => &TELUGU,
        Language::Tamil => &TAMIL,
    }
}

fn classification_index(c: Classification) -> usize {
    match c {
        Classification::Essential => 0,
        Classification::Planned => 1,
        Classification::Discretionary => 2,
        Classification::Impulse => 3,
        Classification::Uncertain => 4,
    }
}

pub fn classification_name(language: Language, c: Classification) -> &'static str {
    get_pack(language).classification_names[classification_index(c)]
}

/// "2026-12-18" -> "18 December" (or localized month name). None if absent/invalid.
pub fn format_local_date(date_local: Option<&str>, language: Language) -> Option<String> {
    let date = date_local?;
    let bytes = date.as_bytes();
    if bytes.len() != 10 || bytes[4] != b'-' || bytes[7] != b'-' {
        return None;
    }
    let month: usize = date[5..7].parse().ok()?;
    let day: u32 = date[8..10].parse().ok()?;
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) {
        return None;
    }
    let name = get_pack(language).months[month - 1];
    Some(format!("{} {}", day, name))
}

/// Single-pass placeholder rendering so merchant text is never re-scanned.
fn render_template(template: &str, amount: &str, merchant: &str, date: Option<&str>) -> String {
    let mut out = String::with_capacity(template.len() + merchant.len() + 16);
    let mut rest = template;
    while let Some(pos) = rest.find('{') {
        out.push_str(&rest[..pos]);
        let after = &rest[pos..];
        if let Some(end) = after.find('}') {
            let token = &after[1..end];
            match token {
                "amount" => out.push_str(amount),
                "merchant" => out.push_str(merchant),
                "date" => {
                    if let Some(d) = date {
                        out.push_str(d);
                    }
                }
                _ => {
                    out.push('{');
                    out.push_str(token);
                    out.push('}');
                }
            }
            rest = &after[end + 1..];
        } else {
            out.push_str(after);
            break;
        }
    }
    out.push_str(rest);
    out
}

pub struct QuestionTxn<'a> {
    pub amount_paise: i64,
    pub merchant: &'a str,
    pub date_local: Option<&'a str>,
}

pub fn build_question(language: Language, tone: Tone, txn: &QuestionTxn<'_>) -> String {
    let pack = get_pack(language);
    let amount = format_paise(txn.amount_paise);
    let date = format_local_date(txn.date_local, language);
    let template = match (tone, date.is_some()) {
        (Tone::Gentle, true) => pack.question_gentle,
        (Tone::Gentle, false) => pack.question_gentle_no_date,
        (Tone::Playful, true) => pack.question_playful,
        (Tone::Playful, false) => pack.question_playful_no_date,
    };
    render_template(template, &amount, txn.merchant, date.as_deref())
}

pub fn build_feedback(language: Language, tone: Tone, classification: Classification) -> String {
    let pack = get_pack(language);
    let idx = classification_index(classification);
    match tone {
        Tone::Gentle => pack.feedback_gentle[idx],
        Tone::Playful => pack.feedback_playful[idx],
    }
    .to_string()
}

pub fn build_assessment_reason(
    language: Language,
    source: crate::types::AssessmentSource,
    label: Classification,
    confidence: Option<f64>,
) -> String {
    let pack = get_pack(language);
    let name = classification_name(language, label);
    match source {
        crate::types::AssessmentSource::Prism => {
            let pct = (confidence.unwrap_or(0.0).clamp(0.0, 1.0) * 100.0).round() as u32;
            pack.assessment_prism
                .replace("{label}", name)
                .replace("{pct}", &pct.to_string())
        }
        crate::types::AssessmentSource::Rubric => pack.assessment_rubric.replace("{label}", name),
        _ => pack.assessment_unknown.to_string(),
    }
}

/// Short, redacted line for the ≤15s preset-voice export clip.
pub fn build_export_roast(
    language: Language,
    amount_paise: i64,
    merchant: &str,
    date_local: Option<&str>,
) -> String {
    let pack = get_pack(language);
    let amount = format_paise(amount_paise);
    let date = format_local_date(date_local, language);
    render_template(pack.export_roast, &amount, merchant, date.as_deref())
}
