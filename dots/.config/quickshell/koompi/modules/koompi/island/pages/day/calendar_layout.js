// the week starts on Monday; each name is a Translation key
const weekDays = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"];

function mondayIndex(date) {
    return (date.getDay() + 6) % 7;
}

function sameDay(a, b) {
    return !!a && !!b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

function addDays(date, days) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days);
}

function monthOf(date, shift) {
    return new Date(date.getFullYear(), date.getMonth() + shift, 1);
}

// six full weeks from the Monday on or before the first, so every month draws the same grid
function monthCells(first) {
    const start = addDays(first, -mondayIndex(first));
    const cells = [];
    for (let i = 0; i < 42; i++)
        cells.push(addDays(start, i));
    return cells;
}

function weekOf(date) {
    const start = addDays(date, -mondayIndex(date));
    const days = [];
    for (let i = 0; i < 7; i++)
        days.push(addDays(start, i));
    return days;
}

// the ISO 8601 week: the one that holds the year's first Thursday is week 1
function isoWeek(date) {
    const thursday = addDays(date, 3 - mondayIndex(date));
    const first = new Date(thursday.getFullYear(), 0, 4);
    return 1 + Math.round((thursday - addDays(first, 3 - mondayIndex(first))) / (7 * 86400000));
}
