// Some browser players report a title and an artist even for a video.
// Match the actual host, never search query strings, and keep everything local.
function isVideo(player) {
    if (!player) return false
    const metadata = player.metadata || {}
    const url = String(metadata["xesam:url"] || "").slice(0, 4096).toLowerCase()
    const host = (url.match(/^https?:\/\/([^/:?#]+)/) || ["", ""])[1]
    const path = url.split(/[?#]/)[0]
    const app = [player.identity, player.desktopEntry, player.dbusName]
        .map(x => String(x || "").toLowerCase().slice(0, 180)).join(" ")
    const mime = String(metadata["xesam:contentType"] || metadata["xesam:mimeType"] || "").toLowerCase()
    if (mime.startsWith("video/")) return true
    if (mime.startsWith("audio/")) return false
    if (/(^|\.)(music\.youtube\.com|music\.yandex\.(ru|com|kz|by)|music\.apple\.com|music\.amazon\.com|open\.spotify\.com|soundcloud\.com|bandcamp\.com|deezer\.com|tidal\.com|music\.vk\.com)$/.test(host)) return false
    if (/(^|\.)(youtube\.com|youtu\.be|youtube-nocookie\.com|twitch\.tv|vimeo\.com|kinopoisk\.ru|vkvideo\.ru|rutube\.ru|netflix\.com|dailymotion\.com|tiktok\.com|bilibili\.com|crunchyroll\.com)$/.test(host)) return true
    if (!host && /youtube music|яндекс музыка|yandex music/i.test(String(player.trackTitle || "").slice(-60))) return false
    const file = path || String(player.trackTitle || "").slice(-255).toLowerCase()
    if (/\.(mp3|m4a|flac|ogg|oga|opus|wav|aac|aiff|alac|wma)$/.test(file)) return false
    if (/\.(mp4|mkv|avi|mov|webm|m4v|mpg|mpeg|ogv|wmv)$/.test(file)) return true
    if (/yandex[. -]*music|яндекс *музыка|spotify|audacious|strawberry|rhythmbox|elisa|lollypop|clementine|musicfox|amberol/.test(app)) return false
    if (/firefox|librewolf|zen.browser|chrom(e|ium)|brave|vivaldi|opera|microsoft.edge|msedge|yandexbrowser|mpv|vlc|celluloid|haruna|totem|dragonplayer/.test(app)) return true
    return false
}
