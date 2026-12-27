"""Validate workbooks against the schemas of ECMA-376.

    python -I validate.py SCHEMAS WORKBOOK_OR_FOLDER...

SCHEMAS is the folder that scripts/fetch-schemas.sh fills. Each part of XML has
to be known by one of the schemas, so a part that no schema describes counts as
a problem too. The script also looks at what a schema cannot say: each part has
a content type, and each relationship has a target.
"""

import posixpath
import sys
import zipfile
from pathlib import Path

from lxml import etree

SCHEMAS = {
    "http://schemas.openxmlformats.org/spreadsheetml/2006/main": "sml.xsd",
    "http://schemas.openxmlformats.org/package/2006/content-types": "opc-contentTypes.xsd",
    "http://schemas.openxmlformats.org/package/2006/relationships": "opc-relationships.xsd",
    "http://schemas.openxmlformats.org/officeDocument/2006/extended-properties": "shared-documentPropertiesExtended.xsd",
    "http://schemas.openxmlformats.org/drawingml/2006/main": "dml-main.xsd",
    "http://schemas.openxmlformats.org/drawingml/2006/chart": "dml-chart.xsd",
    "http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing": "dml-spreadsheetDrawing.xsd",
}
SPACE = "{http://www.w3.org/XML/1998/namespace}space"
PARSER = etree.XMLParser(resolve_entities=False, no_network=True)


def owner(relations):
    """The part that a part of relationships belongs to: the package is ''."""
    folder, name = posixpath.split(relations)
    return posixpath.join(posixpath.dirname(folder), name.removesuffix(".rels"))


def problems(path, schemas):
    found = []
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(set(names)) < len(names):
            found.append("a name is twice in the archive")
        roots = {}
        for name in names:
            if not name.endswith((".xml", ".rels")):
                continue
            root = roots[name] = etree.fromstring(archive.read(name), PARSER)
            # Excel writes this attribute, which keeps the spaces of a text, though the schema omits it.
            for text in root.iter("{*}t"):
                text.attrib.pop(SPACE, None)
            schema = schemas.get(etree.QName(root).namespace)
            if schema is None:
                found.append(f"{name}: no schema for {root.tag}")
            elif not schema.validate(root):
                found.extend(f"{name}: line {e.line}: {e.message}" for e in list(schema.error_log)[:5])
    types = roots["[Content_Types].xml"]
    overrides = {e.get("PartName") for e in types if etree.QName(e).localname == "Override"}
    defaults = {e.get("Extension").lower() for e in types if etree.QName(e).localname == "Default"}
    for name in names:
        extension = name.rpartition(".")[2].lower()
        if name != "[Content_Types].xml" and "/" + name not in overrides and extension not in defaults:
            found.append(f"{name}: no content type")
    found.extend(f"{part}: a content type for a part that is absent" for part in overrides if part[1:] not in names)
    for name in names:
        if not name.endswith(".rels"):
            continue
        base = "/" + posixpath.dirname(owner(name))
        for relation in roots[name]:
            if relation.get("TargetMode") == "External":
                continue
            target = posixpath.normpath(posixpath.join(base, relation.get("Target"))).lstrip("/")
            if target not in names:
                found.append(f"{name}: {relation.get('Id')} has no target {target}")
    return found


def main():
    folder = Path(sys.argv[1])
    schemas = {space: etree.XMLSchema(etree.parse(str(folder / name))) for space, name in SCHEMAS.items()}
    paths = []
    for argument in map(Path, sys.argv[2:]):
        paths.extend(sorted(argument.glob("*.xls[xm]")) if argument.is_dir() else [argument])
    bad = 0
    for path in paths:
        found = problems(path, schemas)
        bad += bool(found)
        for each in found:
            print(f"{path.name}: {each}")
    print(f"{len(paths)} workbooks, {bad} not valid")
    sys.exit(bad > 0 or not paths)


main()
