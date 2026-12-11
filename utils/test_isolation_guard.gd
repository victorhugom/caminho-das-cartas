class_name TestIsolationGuard
extends RefCounted
## Protects the player's real data from automated runs (Consolidation V0.3, priority zero).
##
## An AUTOMATED run (gdUnit4's command-line tool, a visual scenario, or anything started with OMDC_ISOLATED=1) must
## run with a throw-away user data directory: the tools in tools/lib/isolation.ps1 point %APPDATA% at a scratch
## folder and export its path as OMDC_ISOLATED_USERDATA. If an automated run would use any other user:// directory
## (typically the player's real profile, settings and audio configuration), the process stops BEFORE it can write.
## A normal game or editor session is never affected.

const ENV_ROOT := "OMDC_ISOLATED_USERDATA"
const ENV_FORCE := "OMDC_ISOLATED"


## "" when the run is fine; otherwise a human-readable reason it must not continue.
static func evaluate(
	cmdline: PackedStringArray, user_args: PackedStringArray, env_root: String, env_force: String, user_dir: String
) -> String:
	if not _automated(cmdline, user_args, env_force):
		return ""
	if env_root == "":
		return "automated run without an isolated user data directory (%s is not set)" % ENV_ROOT
	var root := _norm(env_root)
	if not _norm(user_dir).begins_with(root):
		return "automated run would use '%s', outside the isolated directory '%s'" % [user_dir, env_root]
	return ""


static func check() -> String:
	return evaluate(
		OS.get_cmdline_args(),
		OS.get_cmdline_user_args(),
		OS.get_environment(ENV_ROOT),
		OS.get_environment(ENV_FORCE),
		OS.get_user_data_dir()
	)


## Stops the process when `check()` fails. Called from the first autoload, before anything can save.
static func enforce() -> void:
	var reason := check()
	if reason == "":
		return
	printerr("[TestIsolationGuard] REFUSING TO RUN: %s" % reason)
	OS.kill(OS.get_process_id())


static func _automated(cmdline: PackedStringArray, user_args: PackedStringArray, env_force: String) -> bool:
	if env_force == "1":
		return true
	for arg in cmdline:
		if arg.ends_with("GdUnitCmdTool.gd"):
			return true
	for arg in user_args:
		if arg.begins_with("--scenario="):
			return true
	return false


static func _norm(path: String) -> String:
	return path.replace("\\", "/").trim_suffix("/").to_lower()
