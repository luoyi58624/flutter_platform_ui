"""Build or check the gallery-only Chinese fallback. See example/README.md."""

import hashlib
from pathlib import Path
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

APP = Path(__file__).resolve().parents[1]
PACKAGES = APP.parents[1]
DEST = APP / "assets/web/GallerySC.ttf"
SOURCE_SHA256 = "a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da"


def characters():
    # Add labels from zh_CN localizations, which live outside the repository.
    chars = set("一二三四五六七八九十日月年星期开上午下今天确定取消全选复制剪切粘贴搜索删除分享撤销重做")
    for package in (APP, PACKAGES / "material2_ui", PACKAGES / "core_widgets"):
        for path in (package / "lib").rglob("*.dart"):
            # 展开面板也会显示示例源文件的中文注释。
            if package == APP and (path.parent.name in {"examples", "previews"} or
                                   path.name in {"select_page.dart", "my_card.dart", "loading_builder.dart"}):
                chars.update(c for c in path.read_text(encoding="utf-8") if ord(c) >= 0x3000)
                continue
            for line in path.read_text(encoding="utf-8").splitlines():
                if not line.lstrip().startswith(("//", "/*", "*")):
                    chars.update(c for c in line.partition("//")[0] if ord(c) >= 0x3000)
    return chars


def build(source, chars):
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_SHA256:
        raise SystemExit("Unexpected font version. Check the source and license before updating.")
    font = TTFont(source, recalcTimestamp=False)
    options = subset.Options()
    options.hinting = False
    options.layout_features = []
    options.name_IDs = ["*"]
    cut = subset.Subsetter(options=options)
    cut.populate(text="".join(sorted(chars)))
    cut.subset(font)
    # Keep the gallery's regular through bold weights, with regular as the default.
    instantiateVariableFont(font, {"wght": (400, 400, 700)}, inplace=True)
    family = "Gallery SC"
    names = {1: family, 2: "Regular", 3: "GallerySC-2.004", 4: family, 6: "GallerySC",
             16: family, 17: "Regular", 25: "GallerySC"}
    for key, value in names.items():
        font["name"].setName(value, key, 3, 1, 0x409)
    font.save(DEST)


if __name__ == "__main__":
    required = characters()
    if len(sys.argv) != 2:
        raise SystemExit("Use --check or supply the original Noto Sans SC variable TTF.")
    if sys.argv[1] != "--check":
        build(Path(sys.argv[1]), required)
    missing = required - set(map(chr, TTFont(DEST).getBestCmap()))
    if missing:
        raise SystemExit("Missing glyphs: " + "".join(sorted(missing)))
    print(f"Covered {len(required)} characters in {DEST.stat().st_size:,} bytes.")
