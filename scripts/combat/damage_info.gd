class_name DamageInfo
extends RefCounted
## Bütün hasar bu kayıtla taşınır (KT2'de ağdan da aynı kayıt gider).

var amount := 0.0
var part := "body"         # "head" | "body"
var source: Node
var kind := "bullet"       # "bullet" | "melee"
var point := Vector3.ZERO
var dir := Vector3.ZERO


static func make(amt: float, p := "body", k := "bullet", src: Node = null) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = amt
	d.part = p
	d.kind = k
	d.source = src
	return d
