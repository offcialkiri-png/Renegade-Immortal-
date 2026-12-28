extends Node3D
## Sun, moon, sky colours and distance haze over a day and night cycle.

const DAY_SECONDS: float = 720.0

var time_of_day: float = 0.34 ## 0 midnight, 0.5 noon

var _sun := DirectionalLight3D.new()
var _environment := Environment.new()
var _sky_material := ShaderMaterial.new()
var _tint_amount: float = 0.0
var _uniform_timer: float = 0.0


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = 77
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var image: Image = noise.get_seamless_image(256, 256)
	image.generate_mipmaps()

	_sky_material.shader = load("res://shaders/sky.gdshader")
	_sky_material.set_shader_parameter("cloud_noise", ImageTexture.create_from_image(image))
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_depth_begin = 40.0
	_environment.fog_depth_end = 125.0
	_environment.fog_density = 0.95
	_environment.fog_sky_affect = 0.0

	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)

	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 45.0
	add_child(_sun)
	_apply(true)


func set_miasma(active: bool, delta: float) -> void:
	_tint_amount = move_toward(_tint_amount, 1.0 if active else 0.0, delta * 0.8)


func _process(delta: float) -> void:
	time_of_day = fposmod(time_of_day + delta / DAY_SECONDS, 1.0)
	_uniform_timer += delta
	var refresh: bool = _uniform_timer > 0.25
	if refresh:
		_uniform_timer = 0.0
	_apply(refresh)


func _apply(refresh_sky: bool) -> void:
	var angle: float = (time_of_day - 0.25) * TAU
	var sun_direction: Vector3 = Vector3(cos(angle), sin(angle), 0.35).normalized()
	var day: float = smoothstep(-0.12, 0.3, sun_direction.y)
	var dusk: float = clampf(1.0 - absf(sun_direction.y) * 3.2, 0.0, 1.0)

	var night_horizon := Color(0.09, 0.12, 0.24)
	var day_horizon := Color(0.70, 0.83, 0.92)
	var horizon: Color = night_horizon.lerp(day_horizon, day).lerp(Color(0.98, 0.62, 0.42), dusk * 0.75)
	var zenith: Color = Color(0.02, 0.03, 0.10).lerp(Color(0.22, 0.45, 0.82), day)
	horizon = horizon.lerp(Color(0.34, 0.36, 0.22), _tint_amount * 0.8)

	# At night the same light acts as the moon, coming from the other side.
	var light_direction: Vector3 = sun_direction if sun_direction.y > -0.05 else -sun_direction
	_sun.basis = Basis.looking_at(-light_direction, Vector3.UP)
	var sun_color: Color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.64, 0.38), dusk)
	_sun.light_color = Color(0.55, 0.65, 0.95).lerp(sun_color, day)
	_sun.light_energy = lerpf(0.25, 1.1, day)

	_environment.ambient_light_color = Color(0.28, 0.34, 0.55).lerp(Color(0.66, 0.74, 0.82), day)
	_environment.ambient_light_energy = lerpf(0.55, 0.75, day)
	_environment.fog_light_color = horizon
	_environment.fog_depth_end = lerpf(125.0, 70.0, _tint_amount)

	if refresh_sky:
		_sky_material.set_shader_parameter("horizon_color", horizon)
		_sky_material.set_shader_parameter("zenith_color", zenith)
		_sky_material.set_shader_parameter("night_amount", 1.0 - day)
