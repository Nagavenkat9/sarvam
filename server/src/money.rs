// Money helpers. All amounts are integer paise; never use floating point for
// arithmetic. Formatting only converts to a display string.

pub const MAX_AMOUNT_PAISE: i64 = 10_000_000_000; // ₹10,00,00,000 per transaction
pub const MAX_BASELINE_PAISE: i64 = 100_000_000_000; // ₹1,00,00,00,000 monthly baseline

/// Group an integer digit string in the Indian numbering system (12,34,567).
pub fn group_indian(int_digits: &str) -> String {
    let digits = int_digits.trim_start_matches('0');
    let digits = if digits.is_empty() { "0" } else { digits };
    let chars: Vec<char> = digits.chars().collect();
    if chars.len() <= 3 {
        return digits.to_string();
    }
    let split = chars.len() - 3;
    let last3: String = chars[split..].iter().collect();
    let rest: String = chars[..split].iter().collect();
    let rest_chars: Vec<char> = rest.chars().collect();
    let mut groups: Vec<String> = Vec::new();
    let mut i = rest_chars.len();
    while i > 0 {
        let start = i.saturating_sub(2);
        groups.push(rest_chars[start..i].iter().collect());
        i = start;
    }
    groups.reverse();
    format!("{},{}", groups.join(","), last3)
}

/// Format integer paise as an Indian rupee string, e.g. 129900 -> "₹1,299".
pub fn format_paise(paise: i64) -> String {
    let whole = paise / 100;
    let frac = paise % 100;
    let base = format!("₹{}", group_indian(&whole.to_string()));
    if frac == 0 {
        base
    } else {
        format!("{}.{:02}", base, frac)
    }
}

/// Sum integer paise with an overflow guard. Returns None on overflow.
pub fn sum_paise(values: impl IntoIterator<Item = i64>) -> Option<i64> {
    let mut total: i64 = 0;
    for v in values {
        total = total.checked_add(v)?;
    }
    Some(total)
}
