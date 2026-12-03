"""Convert archived Reef Canyon CC0 water ambience using its original companding."""
import base64
import hashlib
import json
import math
from pathlib import Path
import re
import struct
import sys
import wave

source = Path(sys.argv[1]) / "apps/blue-hour/studies/reef-canyon"
out = Path(sys.argv[2]) / "assets/audio"
raw = (source / "scuba-recording.ts").read_text()
encoded, = re.findall(r'export const recordedWater="([A-Za-z0-9+/=]+)"', raw)
data = base64.b64decode(encoded, validate=True)
gain = math.log(256) / 127
samples = [round(math.copysign(math.expm1(abs(value - 128) * gain) / 255, value - 128) * 32767) for value in data]
dest = out / "reef_water_recording.wav"
with wave.open(str(dest), "wb") as sink:
    sink.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
    sink.writeframes(struct.pack("<" + "h" * len(samples), *samples))
license_data = json.loads((source / "SCUBA_AUDIO.json").read_text())
license_data.update({
    "output": dest.name, "seconds": len(samples) / 16000,
    "source_embed_sha256": hashlib.sha256(raw.encode()).hexdigest(),
    "output_sha256": hashlib.sha256(dest.read_bytes()).hexdigest(),
    "use": "Water ambience only. Regulator samples remain archived for future equipment support.",
})
(out / "g07_reef_audio_license.json").write_text(json.dumps(license_data, indent=2) + "\n")
