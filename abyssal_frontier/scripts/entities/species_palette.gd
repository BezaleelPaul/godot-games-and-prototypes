class_name SpeciesPalette
extends RefCounted
## Per-species colour identity and depth shading.
##
## The turntable textures already carry each creature's own hue (angler blue,
## jelly violet, eel acid yellow, sub warm steel). This adds the two things a
## baked texture cannot:
##
## 1. Individual shade variation - three morphs, so a shoal is not clones.
## 2. A depth shift - colder and dimmer the deeper you go. The trench visibly
##    darkens while each species keeps its identity.
##
## Deep water is dark, not black: `dim` never reaches zero, so silhouettes stay
## readable and the emissive accents still read as the brightest part of a body.

const MORPHS := [
	Color(0.72, 0.76, 0.86),  # dark morph
	Color(1.00, 1.00, 1.00),  # typical
	Color(1.16, 1.12, 1.02),  # pale morph
]

## Small hue nudge for sheets that are still flat art (kaiju, leviathan).
const HUE := {
	"angler": Color(1.00, 1.00, 1.00),
	"jelly": Color(1.04, 0.94, 1.10),
	"eel": Color(1.04, 1.04, 0.92),
	"kaiju": Color(1.18, 0.82, 0.74),
	"leviathan": Color(1.08, 1.00, 1.14),
}


static func tint(kind: String, depth: float, roll: float) -> Color:
	var morph: Color = MORPHS[mini(int(roll * 3.0), 2)]
	var hue: Color = HUE.get(kind, Color.WHITE)
	var d := clampf(depth, 0.0, 1.0)
	var cold := Color(0.90, 0.95, 1.06).lerp(Color(0.62, 0.76, 1.10), d)
	var dim := lerpf(1.0, 0.62, d)
	return morph * hue * cold * dim
