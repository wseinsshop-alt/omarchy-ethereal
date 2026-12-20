const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const script = fs.readFileSync(process.argv[2] || __dirname + "/home/.config/omarchy/plugins/arch.melody/MediaKind.js", "utf8")
const isVideo = vm.runInNewContext(script + "\nisVideo", {})
const cases = [
    ["Firefox", "https://www.youtube.com/watch?v=abc", true],
    ["Firefox", "https://music.youtube.com/watch?v=abc", false],
    ["Chromium", "https://music.yandex.ru/album/1", false],
    ["Chromium", "https://soundcloud.com/artist/song", false],
    ["Firefox", "https://vkvideo.ru/video", true],
    ["Firefox", "https://www.twitch.tv/a", true],
    ["Firefox", "https://example.com/?next=music.youtube.com", true],
    ["Яндекс Музыка", "", false],
    ["Spotify", "", false],
    ["firefox", "", true],
    ["VLC", "file:///song.FLAC", false],
    ["mpv", "file:///movie.mkv", true],
    ["VLC", "file:///episode.mp3?start=17", false],
    ["mpv", "file:///clip.mp4", true],
    ["Other", "", false]
]
for (const [identity,url,want] of cases) {
    const player = { identity, metadata: { "xesam:url": url }, trackTitle: "<img src='untrusted'>" }
    assert.equal(isVideo(player), want, identity+" "+url)
}
assert.equal(isVideo({identity:"Firefox",metadata:{"xesam:contentType":"audio/mp4"}}),false)
assert.equal(isVideo(null), false)
console.log("Media detection OK")
