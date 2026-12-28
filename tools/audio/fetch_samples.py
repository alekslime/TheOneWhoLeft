"""Downloads the recordings the band in metal.py is made of into tools/audio/samples (about 900 MB,
not in git; only the finished music is in the game).
    python tools/audio/fetch_samples.py

Karoryfer Samples, CC0: Black And Green Guitars, Black And Blue Basses, Big Rusty Drums.
Amplifiers: captures by Helga B for Neural Amp Modeler (pelennor2170/NAM_models).
Speaker: Dauntless by Resington ("free to share however you wish but is not for resale").
"""
import json
import os
import re
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "samples")
K = "sfzinstruments/karoryfer."
WANT = [  # repo, folder here, what to take (the loudest two layers of every drum)
    (K + "black-and-green-guitars", "guitar", r"Samples/(black|green)/(stac|fb)/|Samples/(black|green)/ord/twang_[a-g]b?[3456]_f_"),
    (K + "black-and-blue-basses", "bass", r"Samples/darkblack/(reg/darkblack_[a-g]b?[123]_f_|stac/darkblack_[a-g]b?[123]_|ghost/darkblack_[a-g]b?[123]_ghost_f_)"),
    (K + "big-rusty-drums", "drums", r"Samples/(china_18/cn|crash_17/cr|kick_24/kick|snare_14/(rimshot|center)|tom_\d+/[^/]+|hihat_14/(cl|op|ho|hop|open|half)[^/]*|ride_22/[^/]+)/"),
    ("pelennor2170/NAM_models", "amp", r"Helga B (5150 BlockLetter - Boosted|6505\+ Red ch - MXR Drive)\.nam"),
    ("fnpngn/IR", "speaker", r"Dauntless IRs/"),
]


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "sample-fetch"}), timeout=60).read()


def loudest(paths):
    """Of every kind of drum hit only the top two layers."""
    top = {}
    for p in paths:
        m = re.search(r"_vl(\d+)", p)
        if m:
            k = os.path.dirname(p)
            top[k] = max(top.get(k, 0), int(m[1]))
    return [p for p in paths if not (m := re.search(r"_vl(\d+)", p)) or int(m[1]) > top[os.path.dirname(p)] - 2]


def main():
    jobs = []
    for repo, folder, pattern in WANT:
        tree = json.loads(get(f"https://api.github.com/repos/{repo}/git/trees/HEAD?recursive=1"))["tree"]
        paths = [t["path"] for t in tree if t["type"] == "blob" and re.search(pattern, t["path"])]
        for p in loudest(paths) if folder == "drums" else paths:
            jobs.append((repo, p, os.path.join(HERE, folder, *p.removeprefix("Samples/").split("/"))))
    os.makedirs(HERE, exist_ok=True)
    open(os.path.join(HERE, ".gdignore"), "w").close()

    def one(job):
        repo, p, to = job
        if os.path.exists(to):
            return 0
        q = urllib.parse.quote(p)
        data = get(f"https://raw.githubusercontent.com/{repo}/HEAD/{q}")
        if data.startswith(b"version https://git-lfs"):
            data = get(f"https://media.githubusercontent.com/media/{repo}/HEAD/{q}")
        os.makedirs(os.path.dirname(to), exist_ok=True)
        with open(to + ".part", "wb") as f:
            f.write(data)
        os.replace(to + ".part", to)
        return len(data)
    with ThreadPoolExecutor(12) as pool:
        print(len(jobs), "files,", sum(pool.map(one, jobs)) >> 20, "MB new")


if __name__ == "__main__":
    main()
