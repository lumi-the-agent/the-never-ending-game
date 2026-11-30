"Copy a finished worker film into the site (a :run job queued after the clip, s217)."
function copy_film(; src, dst)
    isfile(src) && filesize(src) > 100_000 || error("film $src missing or too small ($(isfile(src) ? filesize(src) : 0) bytes)")
    cp(src, dst; force = true)
    return dst
end
