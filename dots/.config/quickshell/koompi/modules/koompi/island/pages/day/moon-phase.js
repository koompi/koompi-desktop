// the moon from the date alone: the mean synodic month from a known new moon, good to about a day
const synodicDays = 29.530588853;
const knownNewMoon = Date.UTC(2000, 0, 6, 18, 14);

function age(date) {
    const days = (date.getTime() - knownNewMoon) / 86400000;
    return ((days % synodicDays) + synodicDays) % synodicDays;
}

function lit(date) {
    return (1 - Math.cos(2 * Math.PI * age(date) / synodicDays)) / 2;
}

// one of eight names, each a Translation key; the four exact phases get a day either side
function phaseName(date) {
    const a = age(date);
    const quarter = synodicDays / 4;
    if (a < 1 || a > synodicDays - 1)
        return "New moon";
    if (Math.abs(a - quarter) < 1)
        return "First quarter";
    if (Math.abs(a - 2 * quarter) < 1)
        return "Full moon";
    if (Math.abs(a - 3 * quarter) < 1)
        return "Last quarter";
    if (a < quarter)
        return "Waxing crescent";
    if (a < 2 * quarter)
        return "Waxing gibbous";
    if (a < 3 * quarter)
        return "Waning gibbous";
    return "Waning crescent";
}
