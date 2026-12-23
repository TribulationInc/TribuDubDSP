# TribuDubDSP source-subset-20261223

Local public snapshot. No upload performed. Original code MIT; retained dependency/upstream notices take precedence for their content.

- FAUST compile and controller v0.2 host/hardware tests not performed; original subset only, not a full production bundle.

Checks: python -c import json,pathlib; [json.loads(p.read_text(encoding='utf-8-sig')) for p in pathlib.Path('.').rglob('*.json')]; print('JSON parsed') (exit 0)
