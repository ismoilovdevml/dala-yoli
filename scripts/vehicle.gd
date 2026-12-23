class_name Vehicle extends RigidBody3D
## Off-road vehicle simulation. Forward is +Z, left is +X (matches the models).
## Per wheel: enveloping multi-ray contact, progressive long-travel suspension, and a transient
## (bristle deflection) tyre with combined slip, so the car holds on slopes, digs, slides and hops.

const SPECS := {
	"lc300": {title = "Toyota Land Cruiser 300", mass = 2700.0, torque = 650.0, hz = 1.42, bump = 0.18, droop = 0.24, wheel = 1.05, lift = 0.045, grip = 1.0, com = 0.68, engine = "turbo", nose = 0.52, solid = "r"},
	"lc300vx": {title = "Toyota Land Cruiser 300 VX.R", mass = 2650.0, torque = 650.0, hz = 1.42, bump = 0.18, droop = 0.24, wheel = 1.05, lift = 0.04, grip = 1.0, com = 0.68, engine = "turbo", nose = 0.52, solid = "r"},
	"lc250": {title = "Toyota Land Cruiser 250", mass = 2470.0, torque = 630.0, hz = 1.44, bump = 0.18, droop = 0.25, wheel = 1.05, lift = 0.04, grip = 1.01, com = 0.67, engine = "turbo", nose = 0.53, solid = "r"},
	"lc200": {title = "Toyota Land Cruiser 200", mass = 2750.0, torque = 615.0, hz = 1.4, bump = 0.18, droop = 0.25, wheel = 1.05, lift = 0.05, grip = 1.0, com = 0.68, engine = "diesel", nose = 0.52, solid = "r"},
	"lc70": {title = "Toyota Land Cruiser 70", mass = 1950.0, torque = 430.0, hz = 1.5, bump = 0.19, droop = 0.27, wheel = 1.05, lift = 0.05, grip = 1.03, com = 0.64, engine = "diesel5", nose = 0.54, solid = "fr"},
	"tacoma": {title = "Toyota Tacoma TRD", mass = 2150.0, torque = 440.0, hz = 1.42, bump = 0.2, droop = 0.26, wheel = 1.05, lift = 0.045, grip = 1.02, com = 0.62, engine = "six", nose = 0.57, solid = "r"},
	"hilux": {title = "Toyota Hilux", mass = 2250.0, torque = 500.0, hz = 1.48, bump = 0.18, droop = 0.24, wheel = 1.05, lift = 0.045, grip = 1.0, com = 0.62, engine = "diesel", nose = 0.58, solid = "r"},
	"runner4": {title = "Toyota 4Runner", mass = 2300.0, torque = 460.0, hz = 1.45, bump = 0.18, droop = 0.25, wheel = 1.05, lift = 0.045, grip = 1.0, com = 0.65, engine = "six", nose = 0.53, solid = "r"},
	"runner06": {title = "Toyota 4Runner V8", mass = 2150.0, torque = 415.0, hz = 1.42, bump = 0.2, droop = 0.27, wheel = 1.05, lift = 0.05, grip = 1.04, com = 0.67, engine = "crawler", nose = 0.53, solid = "r"},
	"raptor": {title = "Ford F-150 Raptor", brake = 1.3, mass = 2850.0, torque = 740.0, hz = 1.3, bump = 0.25, droop = 0.3, wheel = 1.05, lift = 0.027, grip = 1.04, com = 0.66, engine = "turbo", nose = 0.57, solid = "r"},
	"ranger": {title = "Ford Ranger Raptor", mass = 2450.0, torque = 583.0, hz = 1.34, bump = 0.22, droop = 0.28, wheel = 1.05, lift = 0.036, grip = 1.03, com = 0.63, engine = "turbo", nose = 0.57, solid = "r"},
	"bronco": {title = "Ford Bronco", mass = 2350.0, torque = 563.0, hz = 1.36, bump = 0.21, droop = 0.28, wheel = 1.05, lift = 0.036, grip = 1.04, com = 0.64, engine = "turbo", nose = 0.54, solid = "r"},
	"wrangler": {title = "Jeep Wrangler", mass = 2050.0, torque = 470.0, hz = 1.4, bump = 0.21, droop = 0.3, wheel = 1.05, lift = 0.045, grip = 1.06, com = 0.62, engine = "six", nose = 0.52, solid = "fr"},
	"jeep41": {title = "Jeep Wrangler 1941", mass = 1950.0, torque = 470.0, hz = 1.42, bump = 0.21, droop = 0.3, wheel = 1.05, lift = 0.045, grip = 1.06, com = 0.64, engine = "six", nose = 0.52, solid = "fr"},
	"rubicon": {title = "Jeep Wrangler Rubicon, tuning", brake = 1.3, mass = 2300.0, torque = 637.0, hz = 1.28, bump = 0.27, droop = 0.36, wheel = 1.2, lift = 0.15, grip = 1.17, com = 0.66, engine = "crawler", nose = 0.53, solid = "fr"},
	"def110": {title = "Land Rover Defender 110 klassik", mass = 2150.0, torque = 400.0, hz = 1.45, bump = 0.2, droop = 0.3, wheel = 1.05, lift = 0.04, grip = 1.04, com = 0.7, engine = "diesel5", nose = 0.49, solid = "fr"},
	"defender": {title = "Land Rover Defender", mass = 2550.0, torque = 550.0, hz = 1.38, bump = 0.2, droop = 0.26, wheel = 1.05, lift = 0.041, grip = 1.0, com = 0.68, engine = "turbo", nose = 0.51, solid = ""},
	"hummer": {title = "GMC Hummer EV", brake = 2.1, mass = 4000.0, torque = 1290.0, hz = 1.35, bump = 0.2, droop = 0.26, wheel = 1.05, lift = 0.05, grip = 1.05, com = 0.60, engine = "ev", nose = 0.50, solid = "", cap = 47.5},
	"rock-crawler": {title = "Qoya zabt etuvchi", mass = 1650.0, torque = 560.0, hz = 1.28, bump = 0.3, droop = 0.36, wheel = 1.0, lift = 0.0, grip = 1.22, com = 0.55, engine = "crawler", nose = 0.5, solid = "fr"},
	"desert-prerunner": {title = "Cho'l poygachisi", mass = 2150.0, torque = 680.0, hz = 1.3, bump = 0.26, droop = 0.3, wheel = 1.05, lift = 0.059, grip = 1.05, com = 0.6, engine = "race", nose = 0.5, solid = "r"},
}
## Road cars. front: share of the torque that goes to the front wheels; drag: air resistance, N per (m/s)^2; press: downforce, N per (m/s)^2;
## stiff: how directly the tyre answers; axle: half track, front and rear axle ahead of the middle, wheel radius, m. Weights and outputs are those of the real cars.
const SPORTS := {
	"porsche": {title = "Porsche 911 GT3", mass = 1510.0, torque = 470.0, hz = 2.0, bump = .075, droop = .085, wheel = 1.0, lift = 0.0, grip = 1.24, com = .50, engine = "gt3", nose = .39, solid = "", front = 0.0, drag = .42, press = .22, stiff = 38.0, brake = 1.25, axle = [.80, 1.20, -1.25, .345]},
	"mustang": {title = "Ford Mustang Shelby Super Snake", mass = 1850.0, torque = 850.0, hz = 1.8, bump = .085, droop = .095, wheel = 1.0, lift = 0.0, grip = 1.25, com = .56, engine = "v8s", nose = .54, solid = "", front = 0.0, drag = .52, press = .12, stiff = 32.0, brake = 1.15, axle = [.80, 1.36, -1.36, .345]},
	"cobra": {title = "AC Cobra 427", mass = 1150.0, torque = 650.0, hz = 1.75, bump = .08, droop = .09, wheel = 1.0, lift = 0.0, grip = 1.16, com = .47, engine = "v8old", nose = .48, solid = "", front = 0.0, drag = .45, press = 0.0, stiff = 28.0, brake = 1.05, axle = [.69, 1.24, -1.03, .33], open = true},
	"challenger": {title = "Dodge Challenger Hellcat", mass = 2020.0, torque = 889.0, hz = 1.7, bump = .09, droop = .10, wheel = 1.0, lift = 0.0, grip = 1.17, com = .56, engine = "v8sc", nose = .56, solid = "", front = 0.0, drag = .56, press = .03, stiff = 30.0, brake = 1.2, axle = [.81, 1.47, -1.48, .355]},
	"huracan": {title = "Lamborghini Huracán", mass = 1560.0, torque = 600.0, hz = 2.3, bump = .06, droop = .07, wheel = 1.0, lift = 0.0, grip = 1.30, com = .45, engine = "v10", nose = .43, solid = "", front = .32, drag = .47, press = .35, stiff = 42.0, brake = 1.35, axle = [.83, 1.31, -1.31, .345]},
	"ferrari": {title = "Ferrari 488 Spider", mass = 1595.0, torque = 760.0, hz = 2.2, bump = .065, droop = .075, wheel = 1.0, lift = 0.0, grip = 1.30, com = .45, engine = "v8t", nose = .415, solid = "", front = 0.0, drag = .41, press = .40, stiff = 42.0, brake = 1.35, axle = [.83, 1.32, -1.33, .345]},
	"m4": {title = "BMW M4 (F82)", mass = 1610.0, torque = 550.0, hz = 2.0, bump = .075, droop = .085, wheel = 1.0, lift = 0.0, grip = 1.25, com = .51, engine = "six_m", nose = .52, solid = "", front = 0.0, drag = .44, cap = 69.5, press = .06, stiff = 36.0, brake = 1.25, axle = [.79, 1.40, -1.41, .34]},
}
## Low road tyres are lost on soft ground.
const ROAD_TYRE := {mud = .55, sand = .60, snow = .62, packed = .72, grass = .74, forest = .72, dirt = .84, ash = .66, riverbed = .74, gravel = .80, rock = .86}
static func of(k: String) -> Dictionary: return SPECS[k] if SPECS.has(k) else SPORTS[k]
## Every car that can be chosen: a car appears as soon as its model is there. Some models may not be passed on, so they are not in the repository (see .gitignore).
static func garage() -> Array: return (SPECS.keys() + SPORTS.keys()).filter(func(k: String) -> bool: return ResourceLoader.exists("res://assets/cars/%s.glb" % k))
static var last := "lc300" # taken along to a map that has no save yet
static var last_tunes := {}
static var SURF := { # grip, rolling resistance, digging drag, roughness amplitude, dust colour
	"grass": [.80, .030, 0.0, .010, Color(.35, .32, .2)], "forest": [.75, .035, .01, .016, Color(.25, .19, .12)], "dirt": [.82, .022, 0.0, .013, Color(.42, .36, .29)],
	"mud": [.54, .07, .06, .014, Color(.14, .115, .09)], "rock": [.95, .014, 0.0, .006, Color(.5, .47, .43)], "gravel": [.72, .04, .02, .020, Color(.45, .42, .37)],
	"sand": [.62, .075, .055, .006, Color(.72, .62, .46)], "snow": [.52, .045, .025, .004, Color(.95, .97, 1.0)], "riverbed": [.62, .06, .02, .028, Color(.4, .4, .38)],
	"asphalt": [1.0, .012, 0.0, .002, Color(.3, .3, .3)], "packed": [.56, .03, .01, .006, Color(.95, .97, 1.0)], "ash": [.60, .05, .03, .014, Color(.10, .095, .095)]}
## peak..peak_to: flat top of the torque curve, rpm; low: share of the torque at idle; lag: how fast the turbo builds up, 1/s; hold: engine braking.
const ENGINES := {
	"diesel": {peak = 1600.0, peak_to = 2900.0, red = 4300.0, low = .72, lag = 2.2, hold = 1.5, shift = .24, final = 3.7, gears = [4.7, 3.1, 2.1, 1.6, 1.25, 1.0]},
	"diesel5": {peak = 1500.0, peak_to = 2700.0, red = 4100.0, low = .74, lag = 2.4, hold = 1.7, shift = .42, final = 4.1, gears = [4.3, 2.55, 1.55, 1.0, .82]},
	"turbo": {peak = 2200.0, peak_to = 4600.0, red = 6100.0, low = .62, lag = 2.8, hold = .9, shift = .13, final = 3.7, gears = [4.7, 3.0, 2.15, 1.77, 1.52, 1.27, 1.0, .85]},
	"six": {peak = 3200.0, peak_to = 4700.0, red = 6000.0, low = .62, lag = 0.0, hold = 1.0, shift = .22, final = 3.9, gears = [4.2, 2.7, 1.85, 1.4, 1.0, .8]},
	"crawler": {peak = 2000.0, peak_to = 4600.0, red = 6300.0, low = .8, lag = 0.0, hold = 1.6, shift = .16, final = 5.1, gears = [3.0, 1.9, 1.3, 1.0]},
	"race": {peak = 3600.0, peak_to = 6200.0, red = 7200.0, low = .5, lag = 0.0, hold = 1.1, shift = .10, final = 4.6, gears = [3.1, 2.1, 1.55, 1.2, 1.0]},
	"flat6": {peak = 2300.0, peak_to = 5200.0, red = 7500.0, low = .60, lag = 4.5, hold = .8, shift = .05, up = .96, fly = .17, final = 3.39, gears = [4.89, 3.17, 2.15, 1.56, 1.18, .94, .76, .61]},
	"v8": {peak = 4200.0, peak_to = 6000.0, red = 7500.0, low = .66, lag = 0.0, hold = .9, shift = .12, up = .95, fly = .22, final = 3.55, gears = [4.70, 2.99, 2.15, 1.77, 1.52, 1.28, 1.0, .85, .69, .64]},
	"v8sc": {peak = 3000.0, peak_to = 5700.0, red = 6300.0, low = .72, lag = 0.0, hold = 1.0, shift = .11, up = .95, fly = .26, final = 2.62, gears = [4.71, 3.14, 2.10, 1.67, 1.29, 1.0, .84, .67]},
	"v10": {peak = 5500.0, peak_to = 7700.0, red = 8500.0, low = .62, lag = 0.0, hold = .9, shift = .05, up = .97, fly = .14, final = 4.10, gears = [3.13, 2.18, 1.63, 1.29, 1.03, .84, .67]},
	"v8t": {peak = 2900.0, peak_to = 5800.0, red = 8000.0, low = .58, lag = 5.0, hold = .8, shift = .05, up = .97, fly = .15, final = 4.38, gears = [3.08, 2.19, 1.63, 1.29, 1.03, .84, .69]},
	"six_m": {peak = 1850.0, peak_to = 5500.0, red = 7500.0, low = .60, lag = 4.5, hold = .8, shift = .06, up = .96, fly = .17, final = 3.46, gears = [4.81, 2.59, 1.70, 1.28, 1.0, .84, .67]},
	"gt3": {peak = 6000.0, peak_to = 7600.0, red = 9000.0, low = .62, lag = 0.0, hold = .9, shift = .04, up = .97, fly = .12, final = 4.10, gears = [3.75, 2.38, 1.72, 1.34, 1.11, .96, .84]},
	"v8s": {peak = 3600.0, peak_to = 6300.0, red = 7500.0, low = .74, lag = 0.0, hold = 1.0, shift = .10, up = .95, fly = .24, final = 3.31, gears = [4.70, 2.99, 2.15, 1.77, 1.52, 1.28, 1.0, .85, .69, .64]},
	"v8old": {peak = 3400.0, peak_to = 5200.0, red = 6600.0, low = .74, lag = 0.0, hold = 1.1, shift = .26, up = .94, fly = .28, final = 3.0, gears = [2.32, 1.69, 1.29, 1.0]},
	"ev": {peak = 700.0, peak_to = 4600.0, red = 11500.0, low = .95, fade = .56, lag = 0.0, hold = 2.2, shift = .02, fly = .40, final = 10.5, gears = [1.0]}} # one gear; full pull from standstill, then steady power
## Depth of the rut a tyre presses into the ground, m. shaders/terrain.gdshader lowers the ground by the same amounts.
const RUT := {"mud": .11, "snow": .10, "sand": .06, "dirt": .02, "forest": .015, "grass": .012, "riverbed": .02, "ash": .03, "packed": .04}

class Wheel:
	var node: Node3D
	var brake: Node3D       # caliper: steers with the wheel, does not spin
	var rest: Vector3
	var r: float
	var front: bool
	var left: bool
	var w := 0.0            # spin, rad/s
	var spin := 0.0
	var s := 0.0            # hub offset from ride height
	var ps := 0.0
	var z := Vector2.ZERO   # tyre deflection: x along, y across
	var load := 0.0
	var contact := false
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var slip := 0.0         # sliding speed at the contact patch, m/s
	var side := 0.0
	var surf := "grass"
	var water := 0.0
	var fx := 0.0
	var dig := 0.0          # how deep a spinning wheel has burrowed, m
	var rut := 0.0          # depth of the track it runs in, m
	var guide := 0.0        # side slope of that track
	var tilt := 0.0         # lean of a solid axle, rad
	var turn := 0.0         # its own steering angle

## Garage. Every car keeps its own choice of each list; the numbers are the defaults.
const STOCK := {color = 0, finish = 0, lift = 0, ride = 1, tyre = 1, power = 0}
const COLORS := [["Zavod rangi", null], ["Oq", Color(.80, .80, .78)], ["Kumush", Color(.42, .44, .46)], ["To'q kulrang", Color(.08, .09, .10)], ["Qora", Color(.008, .008, .01)], ["Qizil", Color(.42, .015, .012)], ["To'q sariq", Color(.62, .13, .01)], ["Sariq", Color(.72, .42, .02)], ["Qum", Color(.45, .34, .20)], ["Harbiy yashil", Color(.10, .13, .055)], ["O'rmon yashili", Color(.02, .17, .065)], ["Moviy", Color(.03, .22, .42)], ["Ko'k", Color(.008, .05, .30)], ["Jigarrang", Color(.25, .10, .04)]]
const FINISH := [["Yaltiroq", .28, .34, 1.0], ["Metallik", .75, .30, 1.0], ["Mat", .05, .72, 0.0]] # metallic, roughness, clearcoat
const LIFT := [["Zavod", 0.0], ["+4 sm", .04], ["+8 sm", .08]]
const RIDE := [["Yumshoq", .88], ["Zavod", 1.0], ["Qattiq", 1.14]]
const POWER := [["Zavod", 1.0], ["+20 %", 1.2], ["+45 %", 1.45]]
const TYRES := [["Yo'l", {asphalt = 1.10, packed = .90, mud = .80, snow = .85, sand = .90, grass = .94, forest = .92, dirt = .96, ash = .93}], ["AT, zavod", {}], ["MT, loy", {asphalt = .92, mud = 1.22, snow = 1.12, sand = 1.06, grass = 1.08, forest = 1.08, dirt = 1.06, riverbed = 1.06, ash = 1.06}]]
const BODY_PAINT := {"defender": "Trim_tex_16", "rock-crawler": "Tube_Black"} # cars whose paint has another name in the model
var tunes := {}             # car -> its choices
var tune: Dictionary = STOCK
var paint: Array = []       # [material, its own colour, its own texture]
var tyre: Dictionary = {}   # grip of the fitted tyres by surface
var ignition := true
var sport := false          # a low road car
var aids := true            # traction and stability control; off lets the tail slide
var look := "lc300"          # the model it wears
var ground := ""            # tests: one surface everywhere
var crank := 0.0            # the starter is turning, s
var parked := false         # handbrake left on

var world: World
var weather: Node
var spec: Dictionary
var kind := ""
var wheels: Array[Wheel] = []
var body: Node3D
var steering_wheel: Node3D
var cockpit: Cockpit
var screen: Windscreen
var gear_parts: RunningGear
var panes: Array[BaseMaterial3D] = [] # windows that are opaque in the model
var hazes: Array[StandardMaterial3D] = []
var overlays: Array[ShaderMaterial] = []
var bands := Vector4.ZERO   # dirt at four heights of the body
var rim := 0.0              # dirt on the wheels
var dirt := Color(.215, .18, .145)
var wheel_at := Vector3.ZERO
var glass: Array[BaseMaterial3D] = []
var lamp_mats: Array[StandardMaterial3D] = []
var head: Array[SpotLight3D] = []
var throttle := 0.0
var brake := 0.0
var steer_in := 0.0
var handbrake := 0.0
var steer := 0.0
var kick := 0.0             # steering feedback from ruts and rocks
var kick_v := 0.0
var gear := 1
var low_range := false
var lock := false
var engine := 90.0          # rad/s
var motor: Dictionary = ENGINES.diesel
var boost := 0.0
var rear_only := false      # 2H
var aired := false          # tyres let down to 15 psi: more grip and a softer ride on loose ground
var drown := 0.0            # 0..1 water in the air intake
var snorkel := false
var flow_v := Vector3.ZERO  # speed of the water around the car
var winch := false
var anchor := Vector3.ZERO
var rope: MeshInstance3D
var shift_t := 0.0
var speed := 0.0            # signed forward speed, m/s
var g_force := Vector3.ZERO
var mud := 0.0
var wet := 0.0
var submerged := 0.0
var shake := 0.0
## Foot of the windscreen (height, forward), measured with tests/hood.gd: the bonnet camera sits there.
const HOOD := {"m4": Vector2(1.04, 1.01), "porsche": Vector2(.92, .97), "mustang": Vector2(.96, .89), "cobra": Vector2(.94, .30), "hummer": Vector2(1.37, 1.20), "jeep41": Vector2(1.34, .63), "lc250": Vector2(1.33, 1.11), "lc300vx": Vector2(1.38, 1.19), "runner06": Vector2(1.35, 1.10), "rubicon": Vector2(1.31, 0.5), "challenger": Vector2(.99, 1.0), "huracan": Vector2(.76, 1.15), "lc300": Vector2(1.38, 1.2), "lc200": Vector2(1.25, 1.2), "lc70": Vector2(1.31, 0.6), "tacoma": Vector2(1.24, 1.4), "hilux": Vector2(1.25, 1.4), "runner4": Vector2(1.21, 1.2), "raptor": Vector2(1.21, 1.5), "ranger": Vector2(1.34, 1.4), "bronco": Vector2(1.38, 1.1), "wrangler": Vector2(1.31, 0.5), "def110": Vector2(1.39, 1.3), "defender": Vector2(1.29, 1.3), "rock-crawler": Vector2(1.2, 0.7), "desert-prerunner": Vector2(1.19, 0.8)}
const OUTLINE := { # what the car hits things with, seen from above: half width, front end, rear end, half width at both ends, how far back the corners reach (tools/outline.py)
	"bronco": [0.99, 2.52, -2.40, 0.50, 0.43, 0.31, 0.53], "challenger": [0.96, 2.51, -2.51, 0.66, 0.84, 0.36, 0.39], "cobra": [0.87, 1.96, -1.97, 0.68, 0.64, 0.33, 0.52], "def110": [1.03, 2.37, -2.36, 0.95, 0.95, 0.08, 0.57],
	"defender": [1.00, 2.53, -2.52, 0.49, 0.35, 0.36, 0.64], "desert-prerunner": [1.00, 2.40, -3.32, 0.90, 0.90, 0.15, 0.17], "hilux": [1.02, 2.77, -2.66, 0.49, 0.94, 0.57, 0.15], "hummer": [1.06, 2.50, -2.46, 0.69, 0.37, 0.34, 0.52],
	"huracan": [1.06, 2.19, -2.23, 0.54, 0.73, 0.60, 0.70], "jeep41": [0.94, 2.16, -2.10, 0.64, 0.40, 0.28, 0.44], "lc200": [0.96, 2.58, -2.48, 0.49, 0.88, 0.41, 0.12], "lc250": [1.00, 2.46, -2.46, 0.60, 0.77, 0.42, 0.54],
	"lc300": [0.98, 2.64, -2.49, 0.49, 0.72, 0.43, 0.42], "lc300vx": [1.00, 2.49, -2.49, 0.64, 0.71, 0.30, 0.42], "lc70": [0.94, 2.04, -2.04, 0.84, 0.65, 0.13, 0.25], "m4": [0.93, 2.32, -2.35, 0.51, 0.67, 0.36, 0.50],
	"mustang": [0.96, 2.33, -2.41, 0.56, 0.57, 0.44, 0.61], "porsche": [0.93, 2.28, -2.29, 0.51, 0.61, 0.42, 0.54], "ranger": [1.06, 2.70, -2.70, 0.47, 0.95, 0.48, 0.63], "raptor": [1.10, 2.76, -2.71, 0.76, 1.02, 0.42, 0.41],
	"rubicon": [1.03, 2.36, -2.11, 0.72, 0.20, 0.54, 0.30], "runner06": [0.98, 2.40, -2.40, 0.61, 0.88, 0.44, 0.25], "runner4": [0.94, 2.53, -2.42, 0.50, 0.74, 0.56, 0.40], "tacoma": [0.98, 2.71, -2.70, 0.60, 0.90, 0.36, 0.50],
	"wrangler": [1.03, 2.12, -2.11, 0.77, 0.20, 0.30, 0.30]}
## Skin of the car in front of its lamps: [head and fog lamps, tail lamps], left side, measured with tests/lampz.gd.
const LAMPS := {
	"m4": [[Vector3(.72, .66, 2.08), Vector3(.55, .66, 2.15)], [Vector3(.62, .86, -2.17)]],
	"porsche": [[Vector3(.72, .62, 1.85)], [Vector3(.62, .72, -2.06)]],
	"mustang": [[Vector3(.74, .66, 2.05)], [Vector3(.66, .78, -2.18)]],
	"cobra": [[Vector3(.58, .60, 1.89)], [Vector3(.56, .55, -1.94)]],
	"hummer": [[Vector3(.70, 1.12, 2.33)], [Vector3(.80, 1.00, -2.18)]],
	"lc250": [[Vector3(.66, 1.00, 2.29)], [Vector3(.74, 1.08, -2.32)]],
	"lc300vx": [[Vector3(.78, 1.05, 2.27)], [Vector3(.72, 1.20, -2.35)]],
	"jeep41": [[Vector3(.50, 1.02, 1.81)], [Vector3(.75, 1.00, -1.78)]],
	"runner06": [[Vector3(.70, 1.02, 2.13)], [Vector3(.80, 1.15, -2.25)]],
	"rubicon": [[Vector3(.49, 1.03, 1.77), Vector3(.30, 1.08, 2.24), Vector3(.80, 1.34, .65)], [Vector3(.72, 1.07, -1.77)]],
	"challenger": [[Vector3(.74, .67, 2.29), Vector3(.59, .67, 2.31)], [Vector3(.60, .82, -2.39)]],
	"huracan": [[Vector3(.67, .53, 1.84)], [Vector3(.66, .73, -2.12)]],
	"lc300": [[Vector3(.72, 1.10, 2.28), Vector3(.80, .70, 2.32)], [Vector3(.80, 1.20, -2.31)]],
	"lc200": [[Vector3(.78, 1.02, 2.18)], [Vector3(.75, 1.15, -2.35)]],
	"lc70": [[Vector3(.53, .98, 1.77)], [Vector3(.82, .90, -1.76)]],
	"tacoma": [[Vector3(.70, .98, 2.49)], [Vector3(.84, 1.00, -2.63)]],
	"hilux": [[Vector3(.72, 1.00, 2.36)], [Vector3(.82, .90, -2.57)]],
	"runner4": [[Vector3(.70, .98, 2.20)], [Vector3(.75, 1.00, -2.27)]],
	"raptor": [[Vector3(.80, .90, 2.57), Vector3(.80, .70, 2.57)], [Vector3(.93, .80, -2.71)]],
	"ranger": [[Vector3(.74, 1.02, 2.37)], [Vector3(.84, 1.00, -2.61)]],
	"bronco": [[Vector3(.69, 1.02, 2.33)], [Vector3(.74, 1.12, -2.04)]],
	"wrangler": [[Vector3(.49, 1.03, 1.77)], [Vector3(.72, 1.07, -1.77)]],
	"def110": [[Vector3(.64, 1.02, 2.24)], [Vector3(.72, .87, -2.36)]],
	"defender": [[Vector3(.65, 1.00, 2.28)], [Vector3(.64, 1.17, -2.10), Vector3(.64, 1.00, -2.10)]],
	"rock-crawler": [[Vector3(.25, 1.82, .35)], [Vector3(.30, .92, -1.90)]],
	"desert-prerunner": [[Vector3(.64, .93, 2.12), Vector3(.72, .62, 2.34)], [Vector3(.85, 1.04, -3.04)]],}
var glow: Array[Dictionary] = [] # {mat, kind}: camera-facing glow of every lamp
var tail_light: OmniLight3D
var lights_on := false
var auto_input := false     # scripted tests drive the car themselves
var prev_v := Vector3.ZERO
var prev_w := Vector3.ZERO
signal felled(at: Vector3, conifer: bool, size: float)
signal hit(strength: float, what: String) # what: tree, rock or ground
signal splash(at: Vector3, strength: float)
var was_wet := false

func setup(k: String) -> void:
	kind = k; spec = of(k).duplicate(); sport = SPORTS.has(k); aids = true; tune = STOCK.duplicate(); for q: String in tunes.get(k, {}): if tune.has(q): tune[q] = int(tunes[k][q])
	var up: float = LIFT[tune.lift][1]; spec.lift += up; spec.com += up * .7; spec.hz *= RIDE[tune.ride][1]; spec.torque *= POWER[tune.power][1]; tyre = TYRES[tune.tyre][1].duplicate()
	if sport: for q: String in ROAD_TYRE: tyre[q] = tyre.get(q, 1.0) * ROAD_TYRE[q]
	paint.clear(); ignition = true; crank = 0.0; motor = ENGINES[spec.engine]; winch = false; rope = null; cockpit = null; boost = 0; drown = 0
	for c in get_children(): c.free()
	wheels.clear(); head.clear(); lamp_mats.clear(); glow.clear()
	mass = spec.mass; center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, spec.com - .08, .05); var m: float = mass
	inertia = Vector3(m * 1.35, m * 1.5, m * .36) if sport else Vector3(m * 1.85, m * 2.0, m * .58); can_sleep = false; continuous_cd = true; contact_monitor = true; max_contacts_reported = 6; linear_damp_mode = DAMP_MODE_REPLACE; angular_damp_mode = DAMP_MODE_REPLACE; linear_damp = 0.0; angular_damp = .15
	low_range = false; rear_only = false
	var pm := PhysicsMaterial.new(); pm.friction = .35; pm.bounce = .05; physics_material_override = pm
	var own := ResourceLoader.exists("res://assets/cars/%s.glb" % k); look = k if own else "lc300"; var scene: Node = load("res://assets/cars/%s.glb" % look).instantiate(); add_child(scene)
	body = scene.find_child("Body", true, false); body.position.y += spec.lift; steering_wheel = scene.find_child("Steering_Wheel", true, false); steering_wheel.reparent(body); wheel_at = to_local(steering_wheel.global_position)
	for c in scene.find_children("Spare_Wheel*", "Node3D", true, false):
		if c.get_parent() != body: c.reparent(body)
	var tris := PackedVector3Array(); screen = Windscreen.new(); screen.name = "Windscreen"; var scr: Array = Cockpit.SCREEN[look]
	overlays.clear(); glass.clear(); panes.clear(); hazes.clear(); var ds: Shader = load("res://shaders/dirt.gdshader")
	for n in ["FL", "FR", "RL", "RR"]:
		var w := Wheel.new(); w.node = scene.find_child("Wheel_" + n, true, false); w.rest = w.node.position; w.front = n[0] == "F"; w.left = n[1] == "L"; w.node.scale = Vector3.ONE * spec.wheel; w.r = w.rest.y * spec.wheel; w.rest.y = w.r
		if sport and not own: var ax: Array = spec.axle; w.r = ax[3]; w.rest = Vector3(ax[0] * (1.0 if w.left else -1.0) / 1.03, ax[3], ax[1] if w.front else ax[2])
		w.rest.x *= 1.03; w.node.position = w.rest; w.brake = scene.find_child("Brake_" + n, true, false); wheels.append(w)
		if w.brake: w.brake.position = w.rest
	center_of_mass = Vector3(0, spec.com - .08, lerpf(wheels[2].rest.z, wheels[0].rest.z, spec.nose))
	snorkel = scene.find_child("*norkel*", true, false) != null or k in ["rubicon", "hilux", "lc70", "lc200", "defender", "rock-crawler"]
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; mi.layers = 2 # layer 2: reflects the probe, is not drawn into it
		var on_body: bool = body.is_ancestor_of(mi) or mi == body; var ov := ShaderMaterial.new(); ov.shader = ds; ov.set_shader_parameter("to_car", global_transform.affine_inverse() * mi.global_transform); ov.set_meta("wheel", not on_body)
		for i in mi.mesh.get_surface_count():
			var mt := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mt == null: continue
			var film: ShaderMaterial = null; var nm: String = mt.resource_name; var q := mt.duplicate() as BaseMaterial3D; mi.set_surface_override_material(i, q)
			if nm.begins_with("Paint"): q.clearcoat_enabled = true; q.clearcoat = 1.0; q.clearcoat_roughness = .03; q.metallic = .28; q.metallic_specular = .5; q.roughness = .34
			if nm.begins_with(BODY_PAINT.get(k, "Paint")) and on_body: paint.append([q, q.albedo_color, q.albedo_texture])
			if not nm in ["Tyre"] and k not in ["rock-crawler", "desert-prerunner"] and on_body: q.cull_mode = BaseMaterial3D.CULL_DISABLED
			if nm.begins_with("Glass"): q.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; q.albedo_color = Color(.015, .02, .022, _tint()); q.roughness = .03; q.metallic = .2; glass.append(q)
			if on_body and (nm.begins_with("Glass") or nm == Cockpit.PANES.get(look, "") or (look == "bronco" and nm.begins_with("Lens_Clear"))):
				var rel: Transform3D = global_transform.affine_inverse() * mi.global_transform; var arr: Array = mi.mesh.surface_get_arrays(i); var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				for j in range(0, ids.size(), 3):
					var p0: Vector3 = rel * vs[ids[j]]; var p1: Vector3 = rel * vs[ids[j + 1]]; var p2: Vector3 = rel * vs[ids[j + 2]]; var nn: Vector3 = (p1 - p0).cross(p2 - p0).normalized(); if absf(nn.z) > .18 and absf(nn.x) < .75 and maxf(p0.z, maxf(p1.z, p2.z)) > float(scr[3]) - .15: tris.append_array([p0, p1, p2])
				film = screen.material(rel)
			if nm == Cockpit.PANES.get(look, ""): panes.append(q)
			if nm.begins_with("Lens_Clear"): q.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; q.albedo_color = Color(.8, .85, .9, _haze()); q.roughness = .02; hazes.append(q)
			if nm.contains("Grille"): q.albedo_color = Color(.16, .16, .17)
			if nm.contains("Soft_top"): q.uv1_scale = Vector3.ONE * 40; q.normal_scale = .5; q.roughness_texture = null; q.roughness = .92
			if nm.begins_with("Chrome"): q.metallic = 1.0; q.roughness = .14
			if nm.begins_with("Lens_Tail"): q.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; q.albedo_color = Color(.55, .02, .015, .6); q.roughness = .05
			for lamp: String in ["LED_Red", "Lens_Red", "Lens_Tail", "LED", "Projector"]: # exported names carry suffixes such as "LED.001"
				if nm.begins_with(lamp): q.set_meta("lamp", lamp); lamp_mats.append(q); break
			if nm.begins_with("Tyre") or nm.begins_with("Tread") or nm == "Sidewall": q.roughness = .92
			if on_body and not nm.begins_with("Glass") and mi != steering_wheel and not steering_wheel.is_ancestor_of(mi): q.next_pass = _overlay(ov, nm)
			elif not on_body: q.next_pass = _overlay(ov, nm)
			if film: (q.next_pass if q.next_pass else q).next_pass = film
	var L: float = wheels[0].rest.z - wheels[2].rest.z; var crawler := k == "rock-crawler"
	for b in ([[Vector3(1.15, .5, L + 1.0), Vector3(0, .95, 0)], [Vector3(1.2, .8, 1.7), Vector3(0, 1.5, -.1)]] if crawler else [[Vector3(1.78, .50, L + 1.65), Vector3(0, .52, -.05)], [Vector3(1.25, .42, 1.9), Vector3(0, .98, -.25)]] if sport else [[Vector3(1.74, .55, L + 1.65), Vector3(0, .92 + spec.lift, -.12)], [Vector3(1.45, .75, 2.5), Vector3(0, 1.55 + spec.lift, -.35)]]):
		var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = b[0]; x.margin = .04; c.shape = x; c.position = b[1]; add_child(c)
	if OUTLINE.has(look): # bumpers, wings and doors as wide and as long as the model
		var o: Array = OUTLINE[look]; var y0: float = .42 if sport else .76 + spec.lift; var pts := PackedVector3Array()
		for y: float in [y0, y0 + .32]:
			for sd: float in [-1.0, 1.0]: pts.append_array([Vector3(sd * o[3], y, o[1]), Vector3(sd * o[0], y, o[1] - o[5]), Vector3(sd * o[0], y, o[2] + o[6]), Vector3(sd * o[4], y, o[2])])
		var hull := ConvexPolygonShape3D.new(); hull.points = pts; hull.margin = .02; var hc := CollisionShape3D.new(); hc.shape = hull; add_child(hc)
	var eye: Vector3 = LAMPS[look][0][0] # the light leaves the lamps of the model
	for sd: float in [-1.0, 1.0]:
		var l := SpotLight3D.new(); l.position = Vector3(eye.x * sd, eye.y + .04 + spec.lift, eye.z + .12); l.rotation = Vector3(deg_to_rad(4 if eye.y < 1.5 else -5), PI, 0); l.spot_range = 85; l.spot_angle = 34; l.spot_attenuation = .7; l.light_energy = 0; l.light_color = Color(1, .93, .82); l.shadow_enabled = sd > 0; l.light_volumetric_fog_energy = .22; add_child(l); head.append(l)
	for side in 2:
		for at: Vector3 in LAMPS[look][side]:
			for sd in [-1.0, 1.0]:
				if side == 0: _glow(Vector3(at.x * sd, at.y, at.z), "head" if at.y > .8 or sport else "fog")
				else: _glow(Vector3(at.x * sd, at.y, at.z), "tail"); _glow(Vector3((at.x - .02) * sd, at.y - .10, at.z), "back")
	tail_light = OmniLight3D.new(); tail_light.position = Vector3(0, .9 + spec.lift, LAMPS[look][1][0].z - .55); tail_light.omni_range = 7; tail_light.omni_attenuation = 1.4; tail_light.light_color = Color(1, .06, .03); tail_light.light_specular = .3; tail_light.light_volumetric_fog_energy = .2; tail_light.light_cull_mask = 0xFFFFFFFF ^ 2; add_child(tail_light)
	body.add_child(screen); screen.transform = global_transform.affine_inverse() * body.global_transform; screen.transform = screen.transform.affine_inverse(); screen.build(self, tris)
	gear_parts = RunningGear.new(); add_child(gear_parts)
	if not sport: gear_parts.build(self) # low cars hide theirs
	set_lights(lights_on); _lamps(); repaint()

func _haze() -> float: return .05 if look == "porsche" else .14 # its lamps have two covers
func _tint() -> float: return .16 if spec.get("open", false) else .55 # only closed cars have dark windows

func repaint() -> void:
	var c: Variant = COLORS[tune.color][1]; var f: Array = FINISH[tune.finish]
	for p: Array in paint:
		var q: BaseMaterial3D = p[0]; q.albedo_color = p[1] if c == null else c; q.albedo_texture = p[2] if c == null else null
		if c != null or tune.finish > 0: q.metallic = f[1]; q.roughness = f[2]; q.clearcoat_enabled = f[3] > 0; q.clearcoat = f[3]

## Garage: paint changes at once, everything else rebuilds the car on the spot.
func choose(what: String, i: int) -> void:
	tune[what] = i; tunes[kind] = tune.duplicate()
	if what in ["color", "finish"]: repaint(); return
	var p := global_position; var y := atan2(global_basis.z.x, global_basis.z.z); setup(kind); place(p, y)

func toggle_engine() -> void:
	if ignition: ignition = false; crank = 0.0
	elif crank <= 0: crank = .95

func _overlay(like: ShaderMaterial, nm: String) -> ShaderMaterial:
	var o := like.duplicate() as ShaderMaterial; var pane: bool = nm == Cockpit.PANES.get(look, "") or nm == Cockpit.RIM.get(look, ""); o.set_meta("wheel", like.get_meta("wheel")); o.set_meta("paint", nm.begins_with("Paint")); o.set_meta("shell", not like.get_meta("wheel") and not pane and not nm.begins_with("Lens")); overlays.append(o); return o

func _glow(at: Vector3, what: String) -> void:
	var o := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(2, 2); o.mesh = q; o.position = at; o.layers = 2; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.extra_cull_margin = 2
	if at.z < 0: o.rotation.y = PI
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/lamp.gdshader"); m.set_shader_parameter("beam", 1.0 if what == "head" else 0.0)
	m.set_shader_parameter("size", {head = .62, fog = .26, tail = .34, back = .22}[what]); m.set_shader_parameter("color", Color(1, .045, .02) if what == "tail" else Color(1, .93, .82)); o.material_override = m; body.add_child(o); glow.append({mat = m, kind = what})

func set_lights(on: bool) -> void:
	lights_on = on
	for l in head: l.light_energy = 14.0 if on else 0.0; l.visible = on

var lamp_state := -1
## Tail lamps glow with the headlights, flare up on the brakes; white lamps show reverse gear.
func _lamps() -> void:
	var braking := brake > .05; var state := int(braking) + 2 * int(lights_on) + 4 * int(gear < 0)
	if state == lamp_state and not glow.is_empty() and glow[0].has("set"): return
	lamp_state = state
	for m in lamp_mats:
		var n: String = m.get_meta("lamp"); var red := n in ["LED_Red", "Lens_Red", "Lens_Tail"]; var e := 0.0
		if red: e = 1.5 if braking else (.45 if lights_on else 0.0) # more than this and the tone mapper washes red out to pink
		else: e = 9.0 if lights_on else .9 # driving lights burn by day as well
		m.emission_enabled = e > 0; m.emission = Color(1, .01, .005) if red else Color(1, .95, .85); m.emission_energy_multiplier = e
	for g in glow:
		g.set = true; var p := 0.0
		match g.kind:
			"head": p = .85 if lights_on else .10
			"fog": p = .7 if lights_on else .0
			"tail": p = 1.0 if braking else (.22 if lights_on else 0.0)
			"back": p = 1.1 if gear < 0 else 0.0
		g.mat.set_shader_parameter("power", p)
	tail_light.light_energy = 1.6 if braking else (.35 if lights_on else 0.0); tail_light.visible = braking or lights_on

func place(at: Vector3, yaw: float) -> void:
	var n := world.normal(at.x, at.z); var y := world.height(at.x, at.z); var way := world.way_at(at)
	if way: var q := way.where(at); if absf(q.z) < 4.2 and q.x > 2.0: n = way.frame(int(q.x / Passage.STEP)).basis.y; y = maxf(y, way.top(q.x))
	var f := Vector3(sin(yaw), 0, cos(yaw)); f = (f - n * f.dot(n)).normalized(); var b := Basis(n.cross(f), n, f)
	global_transform = Transform3D(b, Vector3(at.x, y + .25, at.z)); linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; prev_v = Vector3.ZERO
	for w in wheels: w.dig = 0; w.w = 0; w.z = Vector2.ZERO; w.s = 0; w.ps = 0
	gear = 1; reset_physics_interpolation()

func surface_at(p: Vector3, n: Vector3, col: Object) -> String:
	if ground != "": return ground
	if world.paved_deck(p): return "asphalt" if weather.snow < .8 or world.dry(p) else "packed"
	if absf(p.y - world.height(p.x, p.z)) > .12: return "rock"
	if world.on_road(p.x, p.z): return "snow" if weather.snow > .8 else "asphalt"
	var m := world.surface(p.x, p.z); var alt := p.y - World.snow_line(p.x, p.z)
	if n.y < .74: return "rock"
	if (alt > 0 and world.special(p.x, p.z).r < .5) or (weather.snow > .45 and m.r < .7) or weather.snow > .8: return "packed" if m.r > .45 else "snow"
	if m.a > .4 and p.y > 3.0: return "riverbed"
	if world.special(p.x, p.z).r > .5: return "ash"
	if World.place == "america" and world.special(p.x, p.z).b > .55 and m.r < .5: return "sand"
	if p.y < (5.4 if World.mild else 3.4) and (World.mild or p.x > 700 or p.z < -1350): return "sand"
	var rain: float = weather.wetness
	if m.r > .45: return "mud" if m.g + rain * .45 > .58 else "dirt"
	return "forest" if m.b > .5 else "dirt" if World.place == "america" and world.special(p.x, p.z).g > .5 else "grass"

# ------------------------------------------------------------------ simulation
func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if world == null or wheels.is_empty(): return
	var dt := st.step; var T := st.transform; var up := T.basis.y; var fwd := T.basis.z; var space := st.get_space_state(); var com := T * center_of_mass
	speed = st.linear_velocity.dot(fwd); var av := absf(speed); var m: float = spec.mass; var share := m * .25
	var v0 := prev_v; var w0 := prev_w
	# a trunk gives way if the car brings enough energy; then only that energy is lost, not all the speed
	for i in st.get_contact_count():
		var tc := st.get_contact_collider_object(i) as CollisionObject3D; if tc == null or v0.length() < 2.0: continue
		var tw := tc.shape_owner_get_owner(tc.shape_find_owner(st.get_contact_collider_shape(i))) as CollisionShape3D; if tw == null or not tw.has_meta("tree"): continue
		if not tw.has_meta("cut"):
			var to := tw.global_position - T.origin; to.y = 0; var into := maxf(v0.dot(to.normalized()), 0.0); var need := 130000.0 * pow(float(tw.get_meta("hard")), 2.5); var have: float = .5 * spec.mass * into * into
			if have < need: continue
			tw.set_meta("cut", true); v0 *= sqrt(1.0 - need / have * .8); world.fell.call_deferred(tw, v0, self)
		st.linear_velocity = Vector3(v0.x, st.linear_velocity.y, v0.z); st.angular_velocity = w0; break
	var a := (st.linear_velocity - v0) / dt; prev_v = st.linear_velocity; prev_w = st.angular_velocity; g_force = g_force.lerp(T.basis.inverse() * a / 9.81, .12)
	# steering: slower and shallower with speed; let go of and the wheels run straight by themselves (caster)
	var lim := lerpf(.62, .15, clampf(av / 34.0, 0, 1) ** .85); var beta := 0.0
	if sport and speed > 5.0: # when the tail comes round, the caster turns the front wheels towards where the car is really going; the driver adds to that
		var lv := T.basis.inverse() * (st.linear_velocity + st.angular_velocity.cross(fwd * wheels[0].rest.z)); beta = clampf(atan2(lv.x, maxf(lv.z, 1.0)), -.65, .65); var over := maxf(absf(beta) - .06, 0.0) * signf(beta); beta = over * (.75 if steer_in * beta >= 0 or steer_in == 0 else .55)
	var hold_g := 0.0 # what the front tyres can hold here, g
	for w in wheels: if w.front: hold_g += .5 * float(SURF[w.surf][0]) * float(spec.grip) * float(tyre.get(w.surf, 1.0)) * (1.0 - weather.wetness * .14)
	var free := low_range or handbrake > .1 or not aids # crawling over rocks and drifting take the whole lock
	if not free: lim = minf(lim, atan((wheels[0].rest.z - wheels[2].rest.z) * hold_g * 9.81 / maxf(av * av, 1.0)) + hold_g * .11 + .015) # turned further, the tyre only slides
	var goal := clampf(steer_in * lim + beta, -.68, .68); var back := absf(goal) < absf(steer) or goal * steer < 0
	steer = move_toward(steer, goal, dt * lerpf(2.2, .85, clampf(av / 25.0, 0, 1)) * (1.0 + 2.2 * minf(absf(beta) * 6.0, 1.0)) * ((1.25 + clampf(av / 6.0, 0, 1) * .6) if back else 1.0) * (.85 if aired and av < 4 else 1.0))
	# the ground pulls at the rim: uneven drag left and right, side forces, stones and the walls of a rut
	var align := 0.0; for w in wheels: if w.front and w.contact: align += (w.fx * (6e-5 if w.left else -6e-5) - w.side * 4e-6 + w.normal.dot(T.basis.x) * w.load * 1.2e-5 + w.guide * w.load * 5e-5)
	kick_v += (align * lerpf(1.0, .25, clampf(av / 28.0, 0, 1)) * 160.0 - kick * 420.0 - kick_v * 20.0) * dt; kick = clampf(kick + kick_v * dt, -.15, .15); var ang := steer + kick
	var base: float = wheels[0].rest.z - wheels[2].rest.z
	for w in wheels: w.turn = atan(base * tan(ang) / (base - tan(ang) * w.rest.x)) if w.front else 0.0 # Ackermann: the inner wheel turns tighter
	var q := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP); q.exclude = [get_rid()]; q.collision_mask = 3; q.hit_from_inside = false
	var bump: float = spec.bump; var droop: float = spec.droop; shake = 0.0; submerged = 0.0
	# the water around the car: a tilted plane that follows the waves, and its current
	tube = world.dry(T.origin + Vector3(0, .5, 0)); var sea: Array = world.water_plane(T.origin); flow_v = Vector3.ZERO if tube else sea[1]
	# ---- contacts and suspension
	for w in wheels:
		var sh: float = m * .5 * (spec.nose if w.front else 1.0 - spec.nose); var ks: float = sh * pow(TAU * spec.hz, 2); var sag := sh * 9.81 / ks; var cs := 2.0 * sqrt(ks * sh)
		var hd := (fwd * cos(w.turn) + T.basis.x * sin(w.turn)) if w.front else fwd; var top := T * (w.rest + Vector3(0, bump + .35, 0)); var best := -9.0; w.contact = false
		for k in 5:
			var th := (k - 2) * .42; var o := top + hd * w.r * sin(th); var rc := w.r * cos(th); q.from = o; q.to = o - up * (.35 + bump + droop + rc); var h := space.intersect_ray(q)
			if h.is_empty() or h.normal.dot(up) < .25: continue
			var s := bump + .35 + rc - o.distance_to(h.position)
			if s > best: best = s; w.point = h.position; w.normal = h.normal; w.contact = true
		if w.contact:
			w.surf = surface_at(w.point, w.normal, null); var sf: Array = SURF[w.surf]; var rp: float = sf[3] * (.45 if aired else 1.0)
			best += (sin(w.point.x * 7.3 + w.point.z * 4.1) + sin(w.point.x * 3.1 - w.point.z * 8.7) + sin((w.point.x + w.point.z) * 17.0) * .6) * rp * clampf(av * .4, 0, 1) # small stones and clods
			# a wheel that spins on the spot in soft ground digs itself in; rolling out of the hole undoes it
			var soft: float = {"mud": .09, "sand": .07, "snow": .07, "riverbed": .02, "dirt": .03 * weather.wetness, "ash": .03}.get(w.surf, 0.0)
			w.dig = clampf(w.dig + (clampf((w.slip - 2.5) / 8.0, 0, 1) * clampf(1.0 - av / 3.0, 0, 1) * .05 - .012 - av * .05) * dt, 0.0, soft); best -= w.dig
			# its own track, or one left earlier, is lower than the ground around it, and its walls lead the wheel along
			var deep: float = RUT.get(w.surf, 0.0) * (.7 if aired else 1.0); var sx := T.basis.x * .24; var pt := w.point; var t0 := world.track(pt.x, pt.z)
			w.rut = lerpf(w.rut, t0 * deep, 1.0 - exp(-dt * 9.0)); w.guide = lerpf(w.guide, (world.track(pt.x + sx.x, pt.z + sx.z) - world.track(pt.x - sx.x, pt.z - sx.z)) * deep / .24, 1.0 - exp(-dt * 12.0)); best -= w.rut
			w.s = best
		else: w.s = maxf(w.ps - 3.5 * dt, -droop); w.rut = 0.0; w.guide = 0.0
		var v := (w.s - w.ps) / dt; w.ps = w.s; v = clampf(v, -6, 6); shake += absf(v)
		if w.contact:
			var n := ks * (w.s + sag) * (1.0 + maxf(w.s, 0) * 1.6) + v * cs * (.34 if v > 0 else .52) # progressive spring, digressive damping
			if w.s > bump * .62: n += ks * 6.0 * (w.s - bump * .62) + (maxf(v, 0) * cs * .9 if v > 0 else v * cs * 1.5) # bump stop: soaks the hit up instead of throwing the car back
			w.load = clampf(n, 0, m * 9.81 * 2.2)
		else: w.load = 0.0
	for i in [0, 2]: # anti-roll bars, and springs that sit inboard on a solid axle. In low range the bars are disconnected, so the axles can twist freely.
		var l := wheels[i]; var o := wheels[i + 1]; var solid: bool = ("f" if i == 0 else "r") in spec.solid; var ks: float = m * .5 * (spec.nose if i == 0 else 1.0 - spec.nose) * pow(TAU * spec.hz, 2)
		var bar := (.40 if i == 0 else .22) * (.15 if low_range and av < 9 else 1.0) + (.04 if low_range else .10) * float(solid) - .20 * float(solid)
		if l.contact and o.contact: var f := (l.s - o.s) * ks * bar; f = clampf(f, -l.load, o.load); l.load += f; o.load -= f
		var lean := atan2(l.s - o.s, l.rest.x - o.rest.x) if solid else 0.0; l.tilt = lean; o.tilt = lean
	# ---- drivetrain + tyres, substepped
	var fly: float = motor.get("fly", .32); var stiff: float = spec.get("stiff", 26.0); var stop: float = spec.get("brake", 1.0); var fade: float = motor.get("fade", .38); var N := 8; var h := dt / N; var ratio := 0.0
	if shift_t > 0: shift_t -= dt
	var red: float = motor.red; var fin: float = motor.final
	if gear > 0: ratio = motor.gears[mini(gear, motor.gears.size()) - 1] * fin
	elif gear < 0: ratio = -minf(3.9, motor.gears[0]) * fin
	if low_range: ratio *= 2.6
	var Iw := 1.9 * pow(spec.wheel, 2); var acc: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var vel: Array[Vector2] = []; var dirs: Array = []
	for w in wheels:
		var hd := (fwd * cos(w.turn) + T.basis.x * sin(w.turn)) if w.front else fwd; var f := (hd - w.normal * hd.dot(w.normal)).normalized(); var sd := w.normal.cross(f); var pv := st.linear_velocity + st.angular_velocity.cross(w.point - com); vel.append(Vector2(pv.dot(f), pv.dot(sd))); dirs.append([f, sd])
	var thr := (throttle if shift_t <= 0 else .0) * (1.0 - .75 * drown); var fs: float = 0.0 if rear_only and not low_range else spec.get("front", .5); var two := fs == 0.0
	if sport and aids and speed > 1.0: # traction control: only as much torque as the driven tyres can use
		var sl := 0.0; for w in wheels: if w.contact and (not w.front or fs > 0): sl = maxf(sl, w.w * w.r - av)
		thr *= lerpf(1.0, .12, World.ss(1.1 + av * .06, 3.6 + av * .14, sl))
	if crank > 0: crank -= dt; engine = 24.0 + 5.0 * sin(crank * 55.0); if crank <= 0: ignition = true; engine = 125.0
	var off := not ignition
	if off: thr = 0.0
	boost = move_toward(boost, thr * World.ss(700, motor.peak, engine * 9.549), dt * motor.lag) if motor.lag > 0 else 1.0
	thr *= clampf((float(spec.get("cap", 999.0)) - speed) * .8, 0, 1)
	if gear < 0: thr *= clampf((12.5 - av) * .5, 0, 1) # backwards no faster than about 45 km/h
	if low_range: # crawling: the throttle eases off before the wheels dig in
		var sl := 0.0; for w in wheels: if w.contact: sl = maxf(sl, absf(w.w * w.r) - av)
		thr *= lerpf(1.0, .35, World.ss(1.2, 4.0, sl))
	var hold: float = motor.hold * (2.2 if low_range else 1.0)
	for _k in N:
		var e0 := engine; var rpm := engine * 9.549; var tq: float = spec.torque * (lerpf(motor.low, 1.0, World.ss(600, motor.peak, rpm)) if rpm < motor.peak_to else 1.0 - fade * pow((rpm - motor.peak_to) / (red - motor.peak_to), 1.6)) * lerpf(.75, 1.0, boost)
		if rpm > red: tq = 0
		var te := tq * thr - (18.0 + engine * .13) * hold * (1.0 - thr) + (clampf((85.0 - engine) * 14.0, 0, 260) if engine < 85 else 0.0)
		var mean := 0.0; for w in wheels: mean += w.w * .5 * (fs if w.front else 1.0 - fs)
		var inp := mean * ratio; var sr := clampf(inp / maxf(engine, 40), -1, 2); var tc := (lerpf(.0115, .05, World.ss(.55, .9, sr)) if sport else .0115) * engine * engine * (1.0 - sr) * (1.0 + .75 * maxf(1.0 - maxf(sr, 0), 0)); if sr > 1: tc *= .7
		if thr < .02 and (brake > .1 or handbrake > .5) and av < 1.5: tc *= .15 # no creeping against the brakes
		tc = clampf(tc, -350, spec.torque * 2.1); engine = clampf(engine + (te - tc) / fly * h, 60, red / 9.549 * 1.06); var part := tc * ratio * .9
		if off: part = 0.0; engine = maxf(e0 - (150.0 * h if crank <= 0 else 0.0), 0.0)
		for i in 4:
			var w := wheels[i]; var drive := part * .5 * (fs if w.front else 1.0 - fs); var sf: Array = SURF[w.surf]; var vx := vel[i].x; var vy := vel[i].y; var vs := Vector2(w.w * w.r - vx, -vy); var F := Vector2.ZERO
			if w.contact and w.load > 1:
				var K := w.load * stiff; var mu: float = sf[0] * spec.grip * tyre.get(w.surf, 1.0) * (1.0 - weather.wetness * (.14 if w.surf != "sand" else -.08)); mu *= clampf(1.12 - w.load / (share * 9.81) * .10, .72, 1.12) # load sensitivity
				if w.water > .25: mu *= .85
				if aired: mu *= 1.05 if w.surf == "rock" else 1.18
				w.z += (vs - w.z * absf(w.w * w.r) / .40) * h; var lim2 := mu * (1.0 - .20 * clampf(vs.length() / 7.0, 0, 1)) * w.load; F = w.z * K + vs * w.load * .05
				if F.length() > lim2: F = F.normalized() * lim2; w.z = w.z.limit_length(lim2 / K)
			else: w.z = Vector2.ZERO
			acc[i] += F / N; var bt := brake * stop * (3600.0 if w.front else 2100.0) + (handbrake * 5200.0 if not w.front or parked else 0.0)
			if brake > 0 and av > 3: bt *= 1.0 - .92 * World.ss(.3 + av * .06, .6 + av * .14, -vs.x) # ABS: holds the tyre just short of sliding, where it grips best
			var res: float = bt + (w.load * sf[1] * w.r if w.contact else 6.0) + w.water * absf(w.w) * 9.0; w.w += (drive - F.x * w.r) / Iw * h; w.w = move_toward(w.w, 0, res / Iw * h); w.slip = vs.length(); w.side = F.y
		for i in [0, 2]: # differentials: solid when locked, otherwise the brakes hold back a wheel that spins, harder in low range, so the other one keeps pulling
			var a0 := (wheels[i].w + wheels[i + 1].w) * .5; var b := 1.0 if lock else (.30 if low_range else (.10 if i == 0 else .14)); wheels[i].w = lerpf(wheels[i].w, a0, b); wheels[i + 1].w = lerpf(wheels[i + 1].w, a0, b)
		var fa := (wheels[0].w + wheels[1].w) * .5; var ra := (wheels[2].w + wheels[3].w) * .5; var c := (fa + ra) * .5; var cb := 0.0 if handbrake > .1 or two else (1.0 if low_range else .5)
		for i in 4: wheels[i].w += (c - (fa if i < 2 else ra)) * cb
	# ---- apply
	var water_drag := 0.0
	for i in 4:
		var w := wheels[i]; w.fx = acc[i].x; var hub := T * (w.rest + Vector3(0, minf(w.s, bump), 0)); var lv := _water_at(sea, hub); var was := w.water; w.water = clampf((lv - (hub.y - w.r)) / (w.r * 2.0), 0, 1)
		if w.water > .04 and was <= .04 and st.linear_velocity.length() > 2: splash.emit(Vector3(hub.x, lv, hub.z), clampf(st.linear_velocity.length() / 10.0, .2, 1.5))
		water_drag += w.water * .25
		if not w.contact: continue
		var sf: Array = SURF[w.surf]; var F: Vector3 = w.normal * w.load + dirs[i][0] * acc[i].x + dirs[i][1] * -(-acc[i].y); var pv: Vector2 = vel[i]
		F -= (dirs[i][0] * pv.x + dirs[i][1] * pv.y).limit_length(1.0) * w.load * (sf[2] * (.6 if aired else 1.0) * lerpf(1.0, .7, clampf(w.rut * 8.0, 0, 1)) + w.dig * .9); F += T.basis.x * clampf(w.guide, -.5, .5) * w.load                     # ploughing through soft ground
		st.apply_force(F, w.point + up * w.r * .18 - T.origin)
	for i in 6: # buoyancy and drag of the body itself
		var lp := Vector3(.6 if i % 2 else -.6, .55, (i / 2 - 1) * 1.6); var p := T * lp; var lv := _water_at(sea, p); var dep := clampf(lv - p.y, 0, 1.1)
		if dep > 0: submerged += dep / 6.0; var pv := st.linear_velocity + st.angular_velocity.cross(p - com) - flow_v; st.apply_force(Vector3.UP * dep * 1000 * 9.81 * .9 - pv * (dep * 900.0) - pv * pv.length() * dep * 260.0, p - T.origin)
	var vv := st.linear_velocity; st.apply_central_force(weather.push(T.origin) * m); if sport: st.apply_central_force(-up * vv.length_squared() * float(spec.press))
	st.apply_central_force(-vv * vv.length() * float(spec.get("drag", .85)) - (vv - flow_v) * water_drag * 850.0)
	var intake := T * Vector3(0, 1.75 if snorkel else 1.0, .9); drown = clampf(drown + (dt * .25 if _water_at(sea, intake) > intake.y else -dt * .4), 0, 1)
	if aids and av > (6.0 if sport else 8.0) and handbrake < .1 and not low_range: # stability control: brakes single wheels until the car turns as fast as it is steered
		var ask := clampf(speed * tan(steer) / base, -hold_g * 10.5 / av, hold_g * 10.5 / av); var err := st.angular_velocity.dot(up) - ask
		if absf(err) > .10: st.apply_torque(up * -signf(err) * minf((absf(err) - .10) * 9.0, 2.4) * m)
		var going := st.linear_velocity.slide(up); var hang := going.signed_angle_to(fwd, up) if speed > 0 else 0.0 # and it catches a tail that hangs out
		if absf(hang) > .10: st.apply_torque(up * -signf(hang) * minf((absf(hang) - .10) * 14.0, 3.0) * m)
	if winch: # pulls the nose towards the anchor at walking pace
		var hook := T * Vector3(0, .65, wheels[0].rest.z + .75); var d := anchor - hook; var pull := d.normalized(); var vel_in := (st.linear_velocity + st.angular_velocity.cross(hook - com)).dot(pull)
		if d.length() < 2.2 or d.length() > 42.0: winch = false
		else: st.apply_force(pull * clampf((.95 - vel_in) * m * 9.0, 0, m * 11.0), hook - T.origin)
	var down := 0; for w in wheels: if w.contact: down += 1
	if down < 4 and up.y > .3: st.apply_torque(-fwd * st.angular_velocity.dot(fwd) * m * (1.1 if down < 3 else .5)) # a driver catches the roll before it becomes a rollover
	if not (wheels[0].contact or wheels[1].contact or wheels[2].contact or wheels[3].contact): st.apply_torque(T.basis.x * throttle * -m * .25 + T.basis.x * brake * m * .35)
	for i in st.get_contact_count():
		var im := st.get_contact_impulse(i).length() / m
		if im > .35:
			var what := "ground"; var co := st.get_contact_collider_object(i) as CollisionObject3D
			if co: var ow := co.shape_owner_get_owner(co.shape_find_owner(st.get_contact_collider_shape(i))) as CollisionShape3D; if ow: what = "tree" if ow.shape is CylinderShape3D or ow.shape is CapsuleShape3D else ("rock" if ow.shape is ConvexPolygonShape3D else "ground")
			hit.emit(im, what); break
	# ---- gearbox
	if gear > 0 and shift_t <= 0:
		var wm := absf(speed) / wheels[0].r * absf(ratio) * 9.549 # rpm the road asks for; a slipping wheel must not cause a shift
		if wm > lerpf(.44, motor.get("up", .87), throttle) * red and gear < motor.gears.size(): gear += 1; shift_t = motor.shift
		elif gear > 1 and wm < lerpf(.22, .46 if sport else .42, throttle) * red: gear -= 1; shift_t = motor.shift * .8
	# ---- dirt build-up
	var sl := 0.0
	for w in wheels: if w.contact and w.surf in ["mud", "dirt", "sand", "riverbed", "forest"]: sl += absf(w.w * w.r) * (.0007 if w.surf == "mud" else .00012) + w.slip * (.0012 if w.surf == "mud" else .0001)
	var line := -9.0 # height of the water on the car
	for x in [-1.2, 1.2]: var q2 := T * Vector3(0, 0, x); line = maxf(line, _water_at(sea, q2) - q2.y)
	for i in 4: bands[i] = clampf(bands[i] + sl * [1.0, .75, .42, .20][i] * dt - (1.1 if line > [.30, .62, .98, 1.45][i] else 0.0) * dt - weather.rain * [.004, .006, .010, .016][i] * dt, 0, [1.0, 1.0, .8, .55][i])
	mud = (bands.x + bands.y) * .5; var roll := 0.0; var wade := 0.0; var mix_ := Vector3.ZERO; var part := 0.0
	for w in wheels:
		if w.contact and DIRT.has(w.surf): var k: float = absf(w.w * w.r) * DIRT[w.surf][1] * .25; var c: Color = DIRT[w.surf][0]; roll += k; part += k; mix_ += Vector3(c.r, c.g, c.b) * k # every wheel throws up its own
		wade = maxf(wade, w.water)
	if part > 0.0: mix_ /= part; dirt = dirt.lerp(Color(mix_.x, mix_.y, mix_.z), 1.0 - exp(-dt * roll * 6.0))
	rim = clampf(rim + (roll * .5 - (1.0 if wade > .12 else 0.0) - (.02 if roll < .01 and av > 3 else 0.0)) * dt, 0, .95); wet = move_toward(wet, 1.0 if submerged > .02 or weather.rain > .2 else 0.0, dt * (.8 if submerged > .02 else .06))

var tube := false # inside the glass tunnel
func _water_at(sea: Array, p: Vector3) -> float:
	if tube: return -1e3
	var still := world.water(p.x, p.z); return maxf(still, sea[0].x + sea[0].y * (p.x - global_position.x) + sea[0].z * (p.z - global_position.z)) if sea[2] else still

## Hooks the cable to the nearest tree or rock ahead, or to a ground anchor. Returns what it found, "" when the cable is taken off.
func toggle_winch() -> String:
	if winch: winch = false; return ""
	var way := world.way_at(global_position); var on := way.where(global_position) if way else Vector3.INF
	if way and way.on_deck(on): # out at sea there is only the road to hold on to
		anchor = way.at(clampf(on.x + 24.0 * signf(global_basis.z.dot(way.dir(on.x))), 0.0, way.length)) + Vector3(0, .3, 0); winch = true; return "yer langari"
	var o := global_transform * Vector3(0, .65, wheels[0].rest.z + .75); var sp := SphereShape3D.new(); sp.radius = 26; var q := PhysicsShapeQueryParameters3D.new(); q.shape = sp; q.transform = Transform3D(Basis(), o + global_basis.z * 20.0); q.exclude = [get_rid()]
	var best := 1e9; var found := "yer langari"; anchor = o + global_basis.z * 24.0; anchor.y = world.height(anchor.x, anchor.z) + .3
	for h in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var b := h.collider as CollisionObject3D; var c := (b.shape_owner_get_owner(b.shape_find_owner(h.shape)) if b else null) as CollisionShape3D
		if b == null or c == null or c.shape is HeightMapShape3D or c.shape is CapsuleShape3D: continue
		var at := c.global_position; var tree := c.shape is CylinderShape3D; at.y = world.height(at.x, at.z) + (.9 if tree else .5); var d := at - o; var l := d.length()
		if l < 6 or d.normalized().dot(global_basis.z) < .72 or l * (1.0 if tree else 1.3) > best: continue
		var ray := PhysicsRayQueryParameters3D.create(o, at); ray.exclude = [get_rid()]; var hit_ := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit_ and not (hit_.collider == b and hit_.shape == h.shape) and hit_.position.distance_to(at) > 1.5 and hit_.collider is CollisionObject3D: # another rock in between; the cable may lie on the ground
			var other := hit_.collider.shape_owner_get_owner(hit_.collider.shape_find_owner(hit_.shape)) as CollisionShape3D; if other and not other.shape is HeightMapShape3D: continue
		best = l * (1.0 if tree else 1.3); anchor = at; found = "daraxt" if tree else "tosh"
	winch = true; return found

## Seen from the driver's seat: clear windows, dashboard on, and trim instead of body paint on the inside of the shell.
func clear_glass(on: bool) -> void:
	for q in glass: q.albedo_color.a = .06 if on else _tint()
	for q in hazes: q.albedo_color.a = .03 if on else _haze() # the Bronco has its windscreen in this material
	if on and cockpit == null: cockpit = Cockpit.new(); add_child(cockpit); cockpit.build(self)
	if cockpit: cockpit.visible = on
	steering_wheel.visible = not on
	for o: Node3D in body.find_children("Inside*", "MeshInstance3D", true, false): o.visible = not on # seats and dashboard of the model give way to the finer cabin
	for q in panes: q.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED; q.albedo_color.a = .06 if on else 1.0
	for o in overlays:
		o.set_shader_parameter("belt", float(Cockpit.SCREEN[look][0]) + spec.lift + .02); o.set_shader_parameter("lining", Vector3(.045, .045, .047) if sport else Vector3(.27, .26, .245))
		o.set_shader_parameter("inside", float(Cockpit.SCREEN[look][1]) + .02 if on and o.get_meta("shell") else -99.0)

func _rope() -> void:
	if rope == null:
		rope = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = .011; c.bottom_radius = .011; c.height = 1.0; c.radial_segments = 6; c.rings = 1; rope.mesh = c; rope.top_level = true; rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var q := StandardMaterial3D.new(); q.albedo_color = Color(.55, .10, .06); q.roughness = .8; rope.material_override = q; add_child(rope)
	rope.visible = winch
	if winch: var o := get_global_transform_interpolated() * Vector3(0, .65, wheels[0].rest.z + .75); var d := anchor - o; rope.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1)), o + d * .5)

## Colour that sticks to the car, and how quickly.
## The jungle stands on red laterite.
static func earth(red: bool) -> void:
	SURF.dirt[4] = Color(.55, .27, .15) if red else Color(.42, .36, .29); SURF.mud[4] = Color(.22, .10, .05) if red else Color(.14, .115, .09); DIRT.dirt[0] = Color(.34, .145, .07) if red else Color(.30, .25, .195); DIRT.mud[0] = Color(.17, .070, .036) if red else Color(.105, .085, .065)
static var DIRT := {"mud": [Color(.105, .085, .065), .055], "dirt": [Color(.30, .25, .195), .012], "sand": [Color(.52, .43, .31), .014], "snow": [Color(.86, .90, .95), .030], "riverbed": [Color(.22, .21, .19), .008], "ash": [Color(.05, .048, .05), .014], "asphalt": [Color(.2, .2, .2), 0.0], "packed": [Color(.86, .90, .95), .020], "forest": [Color(.16, .125, .09), .014], "gravel": [Color(.33, .31, .28), .008]}
func set_mud(v: float) -> void: bands = Vector4(1, .8, .45, .2) * v; rim = v; mud = v * .9

## The player's keys: hands turn the wheel and feet press the pedals, neither is there at once. The longer a key is held, the further it goes.
var feet := Vector2.ZERO     # gas, brake
var hands := 0.0
func keys(gas: float, brk: float, turn: float, hand: float, dt: float) -> void:
	feet.x = move_toward(feet.x, gas, dt * (3.2 if gas > feet.x else 9.0)); feet.y = move_toward(feet.y, brk, dt * (2.6 if brk > feet.y else 9.0))
	var back := absf(turn) < absf(hands) or turn * hands < 0; hands = move_toward(hands, turn, dt * lerpf(4.5, 2.3, clampf(absf(speed) / 20.0, 0, 1)) * (1.8 if back else 1.0))
	drive(feet.x, feet.y, hands * lerpf(.45, 1.0, absf(hands)), hand) # gentle around the middle

func drive(gas: float, brk: float, turn: float, hand: float) -> void:
	## gas and brake as pressed by the player; the box picks reverse from standstill
	steer_in = turn; handbrake = maxf(hand, float(parked))
	if gear >= 0:
		if brk > .1 and speed < .8 and gas < .1 and hand < .5: gear = -1; shift_t = .15
	elif gas > .1 and speed > -.8: gear = 1; shift_t = .15
	if gear < 0 and hand > .5: throttle = 0.0; brake = maxf(gas, brk)
	elif gear < 0: throttle = brk; brake = gas
	else: throttle = gas; brake = brk

func _process(dt: float) -> void:
	if wheels.is_empty(): return
	for w in wheels:
		w.spin = fmod(w.spin + w.w * dt, TAU); var y: float = clampf(w.s, -spec.droop, spec.bump); w.node.position = w.node.position.lerp(w.rest + Vector3(0, y - (.015 if aired else 0.0), 0), 1.0 - exp(-dt * 45))
		var camber := w.tilt if ("f" if w.front else "r") in spec.solid else y * (.25 if w.left else -.25); w.node.basis = (Basis(Vector3.UP, w.turn) * Basis(Vector3(0, 0, 1), camber) * Basis(Vector3(1, 0, 0), w.spin)).scaled(Vector3.ONE * spec.wheel)
		if w.brake: w.brake.position = w.node.position; w.brake.basis = (Basis(Vector3.UP, w.turn) * Basis(Vector3(0, 0, 1), camber)).scaled(Vector3.ONE * spec.wheel)
	steering_wheel.rotation.z = -(steer + kick) * 15.0; _rope()
	# seen from outside the body trembles a little; from the seat it must not, the pillars would buzz against the dashboard
	var idle := 0.0 if cockpit and cockpit.visible else sin(Time.get_ticks_msec() * .001 * engine * .5) * .0007 * clampf(1.6 - engine / 260.0, .15, 1); body.position.y = lerpf(body.position.y, .04 + spec.lift + idle, .5); body.rotation.z = idle * 1.2
	for o in overlays: o.set_shader_parameter("bands", bands); o.set_shader_parameter("wet", wet); o.set_shader_parameter("color", dirt); o.set_shader_parameter("rim", rim if o.get_meta("wheel") else -1.0)
	_lamps()
