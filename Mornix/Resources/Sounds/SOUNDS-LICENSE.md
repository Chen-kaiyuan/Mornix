# Mornix alarm sounds

The six .caf files in this folder are synthesised from first principles by
`scripts/gen-alarm-sounds.py` (sine partials, harmonic stacks, envelopes,
seeded noise; numpy + afconvert). No sampled material. The Mornix author
owns them outright and they may ship with the app without attribution.
Regenerate: python3 scripts/gen-alarm-sounds.py --out <dir> --caf <dir>
Two runs produce byte-identical output (md5 listed in docs/reports/m9c2-report.md).
