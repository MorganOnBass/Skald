.pragma library
// SPDX-License-Identifier: GPL-3.0-or-later

function fmtTime(ms) {
    if (!ms || ms < 0)
        ms = 0
    var s = Math.floor(ms / 1000)
    var h = Math.floor(s / 3600)
    var m = Math.floor((s % 3600) / 60)
    var sec = s % 60
    var mm = h > 0 && m < 10 ? "0" + m : "" + m
    return (h > 0 ? h + ":" : "") + mm + ":" + (sec < 10 ? "0" : "") + sec
}

function plural(n, one, many) {
    return n + " " + (n === 1 ? one : many)
}

// Letters printed on a phone keypad, for jumping through long lists.
var keypadLetters = {
    "2": "abc", "3": "def", "4": "ghi", "5": "jkl",
    "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"
}
