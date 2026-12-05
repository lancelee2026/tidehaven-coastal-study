extends RefCounted
class_name CoastCoords

## Single authoritative, reversible coordinate bridge between:
##   - Production Town World W (waterline Y = 0.034, Cottage at (0, 0, 0), Shallow Reef at (41, -3.0, 10), Wreck at (64, -24.32, 60))
##   - Frozen G19 / Bluetime Reef R (waterline Y = 9.0, Shallow Reef at (0.8, 5.94, 38.0))
##
## Exact G07 transform (rotation -90 deg around Y + translation, det = +1 preserving handedness):
##   R -> W:  W.x = 79.0 - R.z,  W.y = R.y - 8.966,  W.z = R.x + 9.2
##   W -> R:  R.x = W.z - 9.2,   R.y = W.y + 8.966,  R.z = 79.0 - W.x
##
## T01 historical island HOME(0, 15, 72) is NOT forced into production town;
## production Cottage shoreline (safeShore (3.2, 0.17, 10.4)) is the primary anchor.

const PRODUCTION_WATERLINE := 0.034
const G19_WATERLINE := 9.0
const Y_OFFSET := PRODUCTION_WATERLINE - G19_WATERLINE # -8.966
const COTTAGE_SEAM_X := 21.932773109243698
const COTTAGE_Z_MIN := -71.0
const COTTAGE_Z_MAX := 38.0

static func reef_to_world(r: Vector3) -> Vector3:
	return Vector3(79.0 - r.z, r.y + Y_OFFSET, r.x + 9.2)

static func world_to_reef(w: Vector3) -> Vector3:
	return Vector3(w.z - 9.2, w.y - Y_OFFSET, 79.0 - w.x)

static func reef_xz_to_world_xz(rx: float, rz: float) -> Vector2:
	return Vector2(79.0 - rz, rx + 9.2)

static func world_xz_to_reef_xz(wx: float, wz: float) -> Vector2:
	return Vector2(wz - 9.2, 79.0 - wx)

static func reef_normal_to_world(rn: Vector3) -> Vector3:
	# Since dW.x/dR.z = -1, dW.y/dR.y = +1, dW.z/dR.x = +1
	return Vector3(-rn.z, rn.y, rn.x).normalized()

static func world_to_reef_tile(w: Vector3) -> Vector2i:
	var r := world_to_reef(w)
	return Vector2i(floori(r.x / 32.0), floori(r.z / 32.0))
