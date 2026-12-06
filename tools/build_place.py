#!/usr/bin/env python3
"""default.project.json 을 읽어 Roblox 스튜디오에서 바로 열 수 있는 .rbxlx 를 만든다.
Rojo 가 없어도 되도록 만든 간단한 빌더 (스크립트/폴더만 지원).

사용법: python3 tools/build_place.py [출력파일]   (기본: BoneASMR.rbxlx)
"""
import json
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
counter = [0]


def ref():
    counter[0] += 1
    return "RBX%08X" % counter[0]


def cdata(text):
    # CDATA 안에 ']]>' 가 있으면 쪼개서 넣기
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, children="", source=None):
    props = '<string name="Name">%s</string>' % escape(name)
    if source is not None:
        props += '<ProtectedString name="Source">%s</ProtectedString>' % cdata(source)
    return '<Item class="%s" referent="%s"><Properties>%s</Properties>%s</Item>\n' % (
        cls, ref(), props, children)


def from_path(name, path):
    full = os.path.join(ROOT, path)
    if os.path.isdir(full):
        kids = "".join(from_path(os.path.splitext(n)[0] if n.endswith(".lua") else n,
                                 os.path.join(path, n))
                       for n in sorted(os.listdir(full)))
        return item("Folder", name, kids)
    src = open(full, encoding="utf-8").read()
    base = os.path.basename(full)
    if base.endswith(".server.lua"):
        return item("Script", base[: -len(".server.lua")], source=src)
    if base.endswith(".client.lua"):
        return item("LocalScript", base[: -len(".client.lua")], source=src)
    return item("ModuleScript", base[: -len(".lua")], source=src)


def from_node(name, node):
    if "$path" in node:
        return from_path(name, node["$path"])
    kids = "".join(from_node(k, v) for k, v in node.items() if not k.startswith("$"))
    return item(node.get("$className", name), name, kids)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "BoneASMR.rbxlx")
    project = json.load(open(os.path.join(ROOT, "default.project.json"), encoding="utf-8"))
    body = "".join(from_node(k, v) for k, v in project["tree"].items() if not k.startswith("$"))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
           + body + "</roblox>\n")
    with open(out, "w", encoding="utf-8") as f:
        f.write(xml)
    print("wrote", out)


if __name__ == "__main__":
    main()
