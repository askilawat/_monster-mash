extends Node

# Google AdMob Official Test Ad Unit IDs (Safe for development & adb testing).
# Replace these with your live AdMob Ad Unit IDs from AdMob Console before Play Store release.
const ANDROID_BANNER_ID: String = "ca-app-pub-3940256099942544/6300978111"
const ANDROID_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const ANDROID_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

signal banner_resized(height_px: int)

# Non-annoying Interstitial Guardrails
const INTERSTITIAL_COOLDOWN_SEC: float = 180.0
const INTERSTITIAL_MIN_GAMES: int = 3
const INTERSTITIAL_GRACE_GAMES: int = 2
const INTERSTITIAL_MIN_RUN_SEC: float = 45.0

var _is_mobile: bool = false
var _initialized: bool = false

var _ad_view: AdView = null
var _banner_visible: bool = false
var _banner_height_px: int = 0
var _banner_nav_reserve_vp: float = 96.0
var _banner_screen_h: float = 1280.0

var _interstitial_ad: InterstitialAd = null
var _interstitial_loading: bool = false
var _rewarded_ad: RewardedAd = null
var _rewarded_loading: bool = false

var _total_runs_session: int = 0
var _runs_since_interstitial: int = 0
var _last_interstitial_time: float = -999.0
var _run_start_time: float = 0.0
var _last_run_duration: float = 0.0
var _watched_rewarded_this_run: bool = false

var _pending_interstitial_cb: Callable = Callable()
var _pending_rewarded_cb: Callable = Callable()
var _pending_rewarded_closed_cb: Callable = Callable()
var _reward_earned_flag: bool = false

func _ready() -> void:
	var os_name := OS.get_name()
	_is_mobile = (os_name == "Android" or os_name == "iOS")
	if _is_mobile:
		_initialize_admob()
	else:
		print("[AD MANAGER] Desktop mode: simulated ad responses enabled.")

func _exit_tree() -> void:
	if _ad_view != null:
		_ad_view.destroy()
		_ad_view = null
	_cleanup_interstitial()
	_cleanup_rewarded()

func _initialize_admob() -> void:
	var init_listener := OnInitializationCompleteListener.new()
	init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		_initialized = true
		print("[AD MANAGER] AdMob initialized.")
		_load_banner()
		_load_interstitial()
		_load_rewarded()
	MobileAds.initialize(init_listener)

func notify_run_started() -> void:
	_run_start_time = Time.get_ticks_msec() * 0.001
	_watched_rewarded_this_run = false
	if _is_mobile and _initialized:
		if _ad_view == null:
			_load_banner()
		if _interstitial_ad == null and not _interstitial_loading:
			_load_interstitial()
		if _rewarded_ad == null and not _rewarded_loading:
			_load_rewarded()

func notify_run_ended() -> void:
	var now := Time.get_ticks_msec() * 0.001
	_last_run_duration = maxf(0.0, now - _run_start_time)
	_total_runs_session += 1
	_runs_since_interstitial += 1

func is_rewarded_ready() -> bool:
	if not _is_mobile:
		return true
	return _rewarded_ad != null

func can_show_interstitial() -> bool:
	if _watched_rewarded_this_run:
		return false
	if _total_runs_session <= INTERSTITIAL_GRACE_GAMES:
		return false
	if _last_run_duration < INTERSTITIAL_MIN_RUN_SEC:
		return false
	if _runs_since_interstitial < INTERSTITIAL_MIN_GAMES:
		return false
	var now := Time.get_ticks_msec() * 0.001
	if (now - _last_interstitial_time) < INTERSTITIAL_COOLDOWN_SEC:
		return false
	if not _is_mobile:
		return false
	return _interstitial_ad != null

func show_interstitial_if_ready(on_finished: Callable) -> void:
	if not can_show_interstitial():
		if on_finished.is_valid():
			on_finished.call()
		return

	_pending_interstitial_cb = on_finished
	_runs_since_interstitial = 0
	_last_interstitial_time = Time.get_ticks_msec() * 0.001

	var cb := FullScreenContentCallback.new()
	cb.on_ad_dismissed_full_screen_content = func() -> void:
		_cleanup_interstitial()
		_load_interstitial()
		_invoke_and_clear_interstitial_cb()
	cb.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		_cleanup_interstitial()
		_load_interstitial()
		_invoke_and_clear_interstitial_cb()
	_interstitial_ad.full_screen_content_callback = cb
	_interstitial_ad.show()

func show_rewarded_revive(on_rewarded: Callable, on_closed: Callable) -> void:
	if not _is_mobile:
		_watched_rewarded_this_run = true
		if on_rewarded.is_valid():
			on_rewarded.call()
		return

	if _rewarded_ad == null:
		_load_rewarded()
		if on_closed.is_valid():
			on_closed.call()
		return

	_reward_earned_flag = false
	_pending_rewarded_cb = on_rewarded
	_pending_rewarded_closed_cb = on_closed

	var cb := FullScreenContentCallback.new()
	cb.on_ad_dismissed_full_screen_content = func() -> void:
		_cleanup_rewarded()
		_load_rewarded()
		call_deferred("_finish_rewarded_flow")
	cb.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		_cleanup_rewarded()
		_load_rewarded()
		_reward_earned_flag = false
		_finish_rewarded_flow()
	_rewarded_ad.full_screen_content_callback = cb

	var reward_listener := OnUserEarnedRewardListener.new()
	reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		_reward_earned_flag = true
		_watched_rewarded_this_run = true
	_rewarded_ad.show(reward_listener)

func show_banner() -> void:
	_banner_visible = true
	if _ad_view != null:
		_ad_view.show()

func hide_banner() -> void:
	_banner_visible = false
	if _ad_view != null:
		_ad_view.hide()

func get_banner_height_vp(screen_h: float) -> float:
	if _banner_height_px <= 0:
		return 120.0
	var win_size := DisplayServer.window_get_size()
	if win_size.y <= 0:
		return 120.0
	return float(_banner_height_px) * (screen_h / float(win_size.y))

func set_banner_bottom_margin(nav_reserve_vp: float, screen_h: float) -> void:
	_banner_nav_reserve_vp = nav_reserve_vp
	_banner_screen_h = maxf(screen_h, 1.0)
	_apply_banner_custom_position()

func _apply_banner_custom_position() -> void:
	if not _is_mobile or _ad_view == null:
		return
	var h_dp: int = _ad_view.get_height()
	var h_px: int = _ad_view.get_height_in_pixels()
	var w_dp: int = _ad_view.get_width()
	if h_dp <= 0 or h_px <= 0:
		return
	var win_size := DisplayServer.window_get_size()
	if win_size.y <= 0:
		return
	var px_per_dp: float = float(h_px) / float(h_dp)
	var win_w_dp: float = float(win_size.x) / px_per_dp
	var win_h_dp: float = float(win_size.y) / px_per_dp
	var nav_px: float = _banner_nav_reserve_vp * (float(win_size.y) / _banner_screen_h)
	var nav_dp: float = nav_px / px_per_dp
	var x_dp: int = maxi(0, int(round((win_w_dp - float(w_dp)) * 0.5)))
	var y_dp: int = maxi(0, int(round(win_h_dp - nav_dp - float(h_dp))))
	_ad_view.set_position(AdPosition.custom(x_dp, y_dp))

func _load_banner() -> void:
	if not _is_mobile or _ad_view != null:
		return
	var adaptive_size := AdSize.get_portrait_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	if adaptive_size.width == 0 and adaptive_size.height == 0:
		adaptive_size = AdSize.BANNER
	_ad_view = AdView.new(ANDROID_BANNER_ID, adaptive_size, AdPosition.BOTTOM)
	var listener := AdListener.new()
	listener.on_ad_loaded = func() -> void:
		if _ad_view != null:
			_banner_height_px = maxi(_ad_view.get_height_in_pixels(), 0)
			_apply_banner_custom_position()
			if _banner_visible:
				_ad_view.show()
			else:
				_ad_view.hide()
			banner_resized.emit(_banner_height_px)
			print("[AD MANAGER] Banner loaded (height_px=%d)." % _banner_height_px)
	listener.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		print("[AD MANAGER] Banner failed to load: %s" % err.message)
	_ad_view.ad_listener = listener
	_ad_view.load_ad(AdRequest.new())

func _load_interstitial() -> void:
	if not _is_mobile or _interstitial_loading or _interstitial_ad != null:
		return
	_interstitial_loading = true
	var loader := InterstitialAdLoader.new()
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial_loading = false
		_interstitial_ad = ad
		print("[AD MANAGER] Interstitial loaded.")
	cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		_interstitial_loading = false
		_interstitial_ad = null
		print("[AD MANAGER] Interstitial failed to load: %s" % err.message)
	loader.load(ANDROID_INTERSTITIAL_ID, AdRequest.new(), cb)

func _load_rewarded() -> void:
	if not _is_mobile or _rewarded_loading or _rewarded_ad != null:
		return
	_rewarded_loading = true
	var loader := RewardedAdLoader.new()
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_loading = false
		_rewarded_ad = ad
		print("[AD MANAGER] Rewarded ad loaded.")
	cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		_rewarded_loading = false
		_rewarded_ad = null
		print("[AD MANAGER] Rewarded ad failed to load: %s" % err.message)
	loader.load(ANDROID_REWARDED_ID, AdRequest.new(), cb)

func _cleanup_interstitial() -> void:
	if _interstitial_ad != null:
		_interstitial_ad.destroy()
		_interstitial_ad = null

func _cleanup_rewarded() -> void:
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null

func _invoke_and_clear_interstitial_cb() -> void:
	var cb := _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	if cb.is_valid():
		cb.call()

func _finish_rewarded_flow() -> void:
	var rw_cb := _pending_rewarded_cb
	var cl_cb := _pending_rewarded_closed_cb
	_pending_rewarded_cb = Callable()
	_pending_rewarded_closed_cb = Callable()
	if _reward_earned_flag:
		if rw_cb.is_valid():
			rw_cb.call()
	else:
		if cl_cb.is_valid():
			cl_cb.call()
