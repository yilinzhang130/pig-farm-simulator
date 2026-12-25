extends RefCounted
## Soft volumes. Each function gives the distance from a point to a shape; join and cut blend two shapes smoothly.
static func ell(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := p - c; var a := (q / r).length(); var b := (q / (r * r)).length(); return a * (a - 1.0) / maxf(b, 0.0001)
static func cone(p: Vector3, a: Vector3, b: Vector3, r0: float, r1: float) -> float:
	var ab := b - a; var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0); return (p - a - ab * t).length() - lerpf(r0, r1, t)
static func join(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k; return minf(a, b) - h * h * k * 0.25
static func cut(a: float, b: float, k: float) -> float: return -join(-a, b, k)
