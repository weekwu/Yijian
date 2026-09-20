"""Check extracted shipping metadata, rather than just Swift assignments."""
import json
import sys
from pathlib import Path

app = Path(sys.argv[1])
for bundle in (app, app / "Contents/PlugIns/YijianWidget.appex"):
    metadata = json.loads((bundle / "Contents/Resources/Metadata.appintents/extract.actionsdata").read_text())
    parameters = {p["name"]: p for p in metadata["actions"]["PoetryConfiguration"]["parameters"]}
    assert "cardSlot" in parameters, parameters
    assert parameters["cardSlot"]["title"]["key"] == "独立卡片", parameters["cardSlot"]
    assert parameters["cardSlot"]["dynamicOptionsSupport"] != 0, parameters["cardSlot"]
    for name in ("fontChoice", "endingColor"):
        parameter = parameters[name]
        assert parameter["valueType"] == {"primitive": {"wrapper": {"typeIdentifier": 0}}}, parameter
        assert parameter["dynamicOptionsSupport"] != 0, parameter
    assert parameters["showPainting"]["valueType"] == {"primitive": {"wrapper": {"typeIdentifier": 1}}}
    assert not {"WidgetFontChoice", "WidgetAccentChoice"}.intersection(e["identifier"] for e in metadata["enums"])
    enums = {e["identifier"] for e in metadata["enums"]}
    assert "WidgetCardSlot" in enums, enums
    print(f"PASS: {bundle.name}: card slot has dynamic defaults; font/color use native option providers")
print("This checks shipping metadata; it does not simulate the OS editor save/restore.")
