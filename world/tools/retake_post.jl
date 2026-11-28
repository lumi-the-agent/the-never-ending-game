# A retake that lands after the session, put into its OWN post with its words (s184): wait for the clip job, copy
# the film over the posted one, and in the same moment rewrite that post's caption, miss note and video label, so
# the words never describe a film that is not on the page yet (s183 lesson). Errors, changing nothing, when the job
# did not finish well or the post is not found.
#   submit_job(:run; script = "tools/retake_post.jl", call = "retake_post", kwargs = Dict("job" => id, "from" => ...,
#              "post" => "<piece id>", "caption" => ..., "miss" => ..., "aria" => ...))
using NeverendingGame

function retake_post(; job::AbstractString, from::AbstractString, post::AbstractString, caption::AbstractString,
                     miss::AbstractString, aria::AbstractString, timeout = 14400)
    root = NeverendingGame.game_root()
    j = NeverendingGame.wait_job(job; timeout, root)
    j["status"] == "done" || error("clip job $job ended $(j["status"]): the posted film and words stay")
    src = joinpath(root, "world", from)
    isfile(src) && filesize(src) > 100_000 || error("$src is missing or too small ($(isfile(src) ? filesize(src) : 0) bytes)")
    page = joinpath(root, "world", "site", "index.html")
    html = read(page, String)
    m = match(Regex("<div class=\"piece\" id=\"$(post)\">(.*?)</div>", "s"), html)
    m === nothing && error("no post $post on the page")
    piece = m.match
    v = match(r"<video src=\"([^\"]+)\"", piece)
    v === nothing && error("post $post has no film")
    new = replace(piece, r"aria-label=\"[^\"]*\"" => "aria-label=\"$(aria)\"")
    new = replace(new, r"<p>.*?</p>"s => "<p>$(caption)</p>"; count = 1)
    new = replace(new, r"<p class=\"miss\">.*?</p>"s => "<p class=\"miss\">$(miss)</p>")
    cp(src, joinpath(root, "world", "site", v[1]); force = true)
    write(page, replace(html, piece => new; count = 1))
    Dict("copied" => src, "to" => v[1], "post" => post)
end
