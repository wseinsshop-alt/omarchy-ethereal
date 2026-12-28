// The sampler writes two optional Celsius values, percent, used GiB and total GiB.
function parse(line) {
    if (typeof line !== "string" || line.length > 64) return null
    const fields = line.trim().split(/\s+/)
    if (fields.length !== 5) return null
    const values = []
    for (let i = 0; i < fields.length; i++) {
        const part = fields[i]
        if (i < 2 && part === "-") {
            values.push(null)
            continue
        }
        if (!/^[0-9]{1,6}(\.[0-9]{1,2})?$/.test(part)) return null
        values.push(Number(part))
    }
    if (values[0] > 200 || values[1] > 200 || values[2] > 100 ||
        values[4] <= 0 || values[3] > values[4]) return null
    return values
}

// Ignore readings from a previous minute or clock epoch after suspend/resume.
function recent(history, now) {
    return history.filter(s => now >= s.at && now - s.at < 60000)
}

function record(history, line, now) {
    const values = parse(line)
    if (!values) return history
    return recent(history, now).slice(-11).concat([{ at: now, values }])
}

function readings(history, peaks, now) {
    const samples = recent(history, now)
    const last = samples[samples.length - 1]
    if (!last || (!peaks && now - last.at > 12000)) return [null, null, null, null, null]
    if (!peaks) return last.values
    return [0, 1, 2, 3, 4].map(i => {
        let peak = null
        for (const sample of samples) {
            const n = sample.values[i]
            if (n !== null && (peak === null || n > peak)) peak = n
        }
        return peak
    })
}

function label(values, index) {
    const value = values[index]
    if (value === null) return "—"
    return Math.round(value) + (index === 2 ? "%" : "°C")
}

function memory(values) {
    return values[3] === null ? "—" : values[3].toFixed(1) + " ГиБ"
}
