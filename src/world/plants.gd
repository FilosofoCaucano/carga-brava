class_name Plants
extends RefCounted
## Trees of the region. Each one has two meshes: the real one, and a light one that takes its place far from the camera,
## so a rounder tree does not cost more than the old one.

const BARK := 0x6E5138
const PALE := 0xC9CBBE                       ## Trunk of the yarumo.
const SAMAN := [0x5E9C44, 0x4F8D3E, 0x6DAA4C]
const MANGO := [0x3F7F3A, 0x4C9040, 0x357336]
const YELLOW := [0xF2C230, 0xE9B01F, 0xF7D35A]
const SILVER := [0xC4D6C2, 0xDCE6DA, 0xAFC6AE]


## [near, far] of a kind of tree.
static func pair(kind: String) -> Array[ArrayMesh]:
	match kind:
		"saman": return [_saman(false), _saman(true)]
		"mango": return [_round(MANGO, false), _round(MANGO, true)]
		"guayacan": return [_round(YELLOW, false), _round(YELLOW, true)]
		"guadua": return [_guadua(6), _guadua(3)]
		"palm": return [_palm(9, true), _palm(6, false)]
		"yarumo": return [_yarumo(false), _yarumo(true)]
		"fern": return [_fern(9), _fern(5)]
		"mangrove": return [_mangrove(false), _mangrove(true)]
	return []


## Samán: the wide umbrella tree of the Cauca valley, on a short trunk that splits into thick limbs.
static func _saman(far: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	var bark := MathX.rgb(BARK)
	b.limb(Vector3.ZERO, Vector3(0.1, 2.5, 0), 0.5, 0.36, 4 if far else 6, bark)
	if far:
		b.blob(Vector3(0, 4.9, 0), Vector3(5.0, 1.35, 5.0), MathX.rgb(SAMAN[0]), 3)
		return b.mesh()
	var tops := [Vector3(2.7, 4.6, 0.6), Vector3(-1.4, 4.8, 2.4), Vector3(-1.7, 4.5, -2.2), Vector3(1.2, 4.9, -2.7)]
	for i in tops.size():
		b.limb(Vector3(0.1, 2.3, 0), tops[i], 0.24, 0.1, 3, bark)
		b.blob(tops[i] + Vector3(0, 0.35, 0), Vector3(2.7, 1.05, 2.5), MathX.rgb(SAMAN[i % 3]), i)
	b.blob(Vector3(0, 5.7, 0), Vector3(3.3, 1.15, 3.2), MathX.rgb(SAMAN[2]), 7)
	return b.mesh()


## Mango and guayacán: a round crown made of a few masses of leaves.
static func _round(colors: Array, far: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	var bark := MathX.rgb(BARK)
	b.limb(Vector3.ZERO, Vector3(-0.08, 2.0, 0.05), 0.26, 0.18, 4 if far else 5, bark)
	if far:
		b.blob(Vector3(0, 3.5, 0), Vector3(2.15, 1.85, 2.15), MathX.rgb(colors[0]), 5)
		return b.mesh()
	b.limb(Vector3(-0.08, 1.8, 0.05), Vector3(1.0, 2.9, 0.4), 0.13, 0.06, 3, bark)
	b.limb(Vector3(-0.08, 1.8, 0.05), Vector3(-0.9, 2.8, -0.5), 0.13, 0.06, 3, bark)
	b.blob(Vector3(0.95, 3.1, 0.45), Vector3(1.35, 1.1, 1.3), MathX.rgb(colors[1]), 1)
	b.blob(Vector3(-0.85, 3.0, 0.65), Vector3(1.3, 1.05, 1.25), MathX.rgb(colors[2]), 2)
	b.blob(Vector3(-0.35, 3.15, -1.0), Vector3(1.35, 1.1, 1.2), MathX.rgb(colors[0]), 3)
	b.blob(Vector3(0.05, 4.25, 0.05), Vector3(1.55, 1.25, 1.5), MathX.rgb(colors[1]), 4)
	return b.mesh()


## Guadua: a clump of tall bamboo that bends outwards.
static func _guadua(canes: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	for i in canes:
		var a := TAU * i / canes + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var green := MathX.rgb([0x7FA046, 0x6B9140, 0x90AE52][i % 3])
		var knee := out * 0.8 + Vector3(0, 5.0 + 0.5 * (i % 3), 0)
		var tip := out * 2.5 + Vector3(0, 7.4 + 0.6 * (i % 3), 0)
		b.limb(out * 0.35, knee, 0.1, 0.08, 3, green)
		b.limb(knee, tip, 0.08, 0.03, 3, green)
		b.blob(knee.lerp(tip, 0.35) + out * 0.2, Vector3(0.95, 1.25, 0.95), green.darkened(0.12), i)
		b.blob(tip - out * 0.1, Vector3(0.95, 0.7, 0.95), green.lightened(0.06), i + 4)
	return b.mesh()


static func _palm(fronds: int, nuts: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	var bark := MathX.rgb(0x9A8767)
	var top := Vector3(0.55, 8.0, 0)
	b.limb(Vector3.ZERO, Vector3(0.12, 4.0, 0), 0.26, 0.18, 5 if nuts else 3, bark)
	b.limb(Vector3(0.12, 4.0, 0), top, 0.18, 0.14, 5 if nuts else 3, bark)
	for i in fronds:
		b.frond(top, TAU * i / fronds, 0.75 if i % 2 else 0.3, 3.3, 0.42, MathX.rgb([0x4F9440, 0x5DA34A, 0x43853A][i % 3]))
	if nuts:
		for i in 3:
			b.blob(top + Vector3(cos(i * 2.1) * 0.25, -0.25, sin(i * 2.1) * 0.25), Vector3.ONE * 0.17, MathX.rgb(0x6E7F35), i)
	return b.mesh()


## Yarumo: a pale trunk with a few arms, each one with a star of silver leaves that shines in the mist.
static func _yarumo(far: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	var pale := MathX.rgb(PALE)
	b.limb(Vector3.ZERO, Vector3(0, 5.6, 0), 0.22, 0.13, 3 if far else 5, pale)
	var tops := [Vector3(0, 7.3, 0), Vector3(1.7, 6.3, 0.5), Vector3(-1.2, 6.5, 1.2), Vector3(-0.5, 6.2, -1.7)]
	for i in tops.size():
		if far:
			if i != 3:
				b.blob(tops[i], Vector3(1.35, 0.45, 1.35), MathX.rgb(SILVER[0]), i)
			continue
		b.limb(Vector3(0, 5.0 if i else 5.6, 0), tops[i], 0.1, 0.07, 3, pale)
		for k in 7:
			b.frond(tops[i], TAU * k / 7.0 + i, 0.25, 1.45, 0.36, MathX.rgb(SILVER[(i + k) % 3]))
	return b.mesh()


static func _fern(fronds: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	b.limb(Vector3.ZERO, Vector3(0.1, 3.0, 0), 0.2, 0.15, 4, MathX.rgb(0x4B3A2A))
	for i in fronds:
		b.frond(Vector3(0.1, 3.0, 0), TAU * i / fronds, 0.7 if i % 2 else 0.35, 2.5, 0.4, MathX.rgb([0x3A9550, 0x4BA85E][i % 2]))
	return b.mesh()


static func _mangrove(far: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	var bark := MathX.rgb(0x6B4B38)
	for i in (3 if far else 6):
		var a := TAU * i / (3.0 if far else 6.0)
		b.limb(Vector3(cos(a) * 1.4, -0.5, sin(a) * 1.4), Vector3(0, 2.0, 0), 0.07, 0.1, 3, bark)
	b.limb(Vector3(0, 1.8, 0), Vector3(0, 3.2, 0), 0.2, 0.14, 4, bark)
	if far:
		b.blob(Vector3(0, 4.0, 0), Vector3(2.4, 1.3, 2.4), MathX.rgb(0x3A8450), 2)
		return b.mesh()
	b.blob(Vector3(1.0, 3.7, 0.4), Vector3(1.6, 0.95, 1.5), MathX.rgb(0x347A4A), 1)
	b.blob(Vector3(-0.9, 3.8, 0.7), Vector3(1.5, 0.95, 1.5), MathX.rgb(0x3F8A50), 2)
	b.blob(Vector3(-0.1, 3.8, -1.0), Vector3(1.6, 0.95, 1.4), MathX.rgb(0x2F7045), 3)
	b.blob(Vector3(0.05, 4.7, 0.05), Vector3(1.5, 0.85, 1.4), MathX.rgb(0x4A965A), 4)
	return b.mesh()


## Coffee bush with its red cherries.
static func coffee() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.62, 0), Vector3(0.92, 0.72, 0.92), MathX.rgb(0x2A6B37), 1)
	b.blob(Vector3(0.05, 1.25, 0), Vector3(0.62, 0.6, 0.62), MathX.rgb(0x377F42), 2)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var at := Vector3(cos(a) * 0.86, 0.75 + 0.14 * (i % 2), sin(a) * 0.86)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.12
		b.leaf(at - side, at + Vector3(0, 0.2, 0), at + side, Vector3(cos(a), 0.4, sin(a)), MathX.rgb(0xD2392F))
	return b.mesh()
