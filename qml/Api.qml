// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6

// Subsonic / OpenSubsonic REST client. Qt 5.6 means ES5: var, no arrows.
QtObject {
    id: api
    property QtObject settings
    property QtObject offline

    readonly property string clientName: "skald"
    readonly property string apiVersion: "1.16.1"

    // OpenSubsonic API key (preferred): sent alone, never with u/t/s/p, or
    // the server answers error 43.
    function _keyAuth(apiKey) {
        return "apiKey=" + encodeURIComponent(apiKey) + "&v=" + apiVersion + "&c=" + clientName + "&f=json"
    }

    // Classic Subsonic token auth, for servers without API keys.
    function _auth(user, token, salt) {
        return "u=" + encodeURIComponent(user) + "&t=" + token + "&s=" + salt
                + "&v=" + apiVersion + "&c=" + clientName + "&f=json"
    }

    function _query(params) {
        var parts = [settings.apiKey !== "" ? _keyAuth(settings.apiKey)
                                            : _auth(settings.user, settings.token, settings.salt)]
        for (var k in params) {
            var v = params[k]
            if (v === undefined || v === null || v === "")
                continue
            if (Array.isArray(v)) {
                for (var i = 0; i < v.length; i++)
                    parts.push(k + "=" + encodeURIComponent(v[i]))
            } else {
                parts.push(k + "=" + encodeURIComponent(v))
            }
        }
        return parts.join("&")
    }

    function normalizeServer(server) {
        var base = (server || "").trim().replace(/\/+$/, "")
        if (base !== "" && !/^https?:\/\//i.test(base))
            base = "https://" + base
        return base
    }

    function url(endpoint, params) {
        return normalizeServer(settings.server) + "/rest/" + endpoint + ".view?" + _query(params || {})
    }

    // quality: "raw" (the original file, untouched, for the DAC) or
    // "opus<kbps>", transcoded by the server. Opus rather than MP3/AAC because
    // it carries its own encoder delay and end trimming, so albums stay
    // gapless. offsetSec starts a transcoded stream part-way in (OpenSubsonic
    // transcodeOffset); originals resume by byte range instead.
    function streamUrl(id, quality, offsetSec) {
        var params = { id: id }
        if (!quality || quality === "raw") {
            params.format = "raw"
        } else {
            params.format = "opus"
            params.maxBitRate = parseInt(quality.replace("opus", ""), 10)
        }
        if (offsetSec > 0)
            params.timeOffset = offsetSec
        return url("stream", params)
    }

    function coverUrl(coverArt, size) {
        return coverArt ? url("getCoverArt", { id: coverArt, size: size || 300 }) : ""
    }

    function _get(fullUrl, cb) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (xhr.status !== 200) {
                if (cb) cb(xhr.status === 0 ? "No connection to the server" : "HTTP " + xhr.status, null)
                return
            }
            var r
            try {
                r = JSON.parse(xhr.responseText)["subsonic-response"]
            } catch (e) {
                if (cb) cb("Not a Subsonic server (bad response)", null)
                return
            }
            if (!r || r.status !== "ok") {
                if (cb) cb(r && r.error ? r.error.message : "Server error", null)
                return
            }
            if (cb) cb(null, r)
        }
        xhr.open("GET", fullUrl)
        xhr.send()
    }

    function call(endpoint, params, cb) {
        _get(url(endpoint, params), cb)
    }

    function makeSalt() {
        var hex = "0123456789abcdef", s = ""
        for (var i = 0; i < 16; i++)
            s += hex.charAt(Math.floor(Math.random() * 16))
        return s
    }

    // Signs in with an API key: checks it with ping, finds whose it is with
    // tokenInfo, then stores server, key and username, and wipes any old
    // password-derived token.
    function loginWithKey(server, apiKey, cb) {
        var base = normalizeServer(server)
        var key = apiKey.trim()
        _get(base + "/rest/ping.view?" + _keyAuth(key), function(err, r) {
            if (err) {
                cb(err, null)
                return
            }
            var serverName = (r.type ? r.type + " " : "") + (r.serverVersion || r.version || "")
            _get(base + "/rest/tokenInfo.view?" + _keyAuth(key), function(e2, info) {
                settings.server = base
                settings.apiKey = key
                settings.user = !e2 && info.tokenInfo ? info.tokenInfo.username : ""
                settings.salt = ""
                settings.token = ""
                cb(null, serverName)
            })
        })
    }

    // Password login, for servers without API keys: checks the credentials
    // with ping, then stores server, user, salt and token. The password
    // goes no further than this function.
    function login(server, user, password, cb) {
        var base = normalizeServer(server)
        var salt = makeSalt()
        var token = Qt.md5(password + salt)
        _get(base + "/rest/ping.view?" + _auth(user, token, salt), function(err, r) {
            if (err) {
                cb(err, null)
                return
            }
            settings.server = base
            settings.user = user
            settings.salt = salt
            settings.token = token
            settings.apiKey = ""
            cb(null, (r.type ? r.type + " " : "") + (r.serverVersion || r.version || ""))
        })
    }

    // Songs for a list page. cb(err, songs, meta)
    function songsFor(kind, id, cb) {
        if (kind === "album") {
            // A fully downloaded album works without the server.
            if (offline && offline.albumState(id) === "done") {
                var stored = offline.album(id)
                cb(null, stored.song || [], stored)
                return
            }
            call("getAlbum", { id: id }, function(e, r) {
                cb(e, r ? (r.album.song || []) : null, r ? r.album : null)
            })
        } else if (kind === "playlist") {
            call("getPlaylist", { id: id }, function(e, r) {
                cb(e, r ? (r.playlist.entry || []) : null, r ? r.playlist : null)
            })
        } else if (kind === "starred") {
            call("getStarred2", {}, function(e, r) {
                cb(e, r ? (r.starred2.song || []) : null, null)
            })
        } else if (kind === "random") {
            call("getRandomSongs", { size: 100 }, function(e, r) {
                cb(e, r ? (r.randomSongs.song || []) : null, null)
            })
        } else {
            cb("Unknown list: " + kind, null, null)
        }
    }
}
