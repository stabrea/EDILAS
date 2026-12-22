extends Node
## Downloads only the configured GitHub release asset into a private staging file.
## A matching digest is integrity evidence, not publisher authentication.
const Release = preload("res://updater/release.gd")
const Installer = preload("res://updater/android_installer.gd")
const MAX_REDIRECTS := 5
const IDLE_TIMEOUT_MS := 30_000
signal finished(result: Dictionary)
var _http: HTTPRequest
var _stage := ""
var _busy := false
var _size := 0
var _digest := ""
var _redirects := 0
var _last_progress_ms := 0
var _received := 0

static func valid_request(owner: String, repo: String, version: int, url: String, size: int, digest: String, tag: String = "") -> bool:
 if not Release.validate_repo(owner,repo) or version < 1 or version > Release.MAX_VERSION or size < 1 or size > Release.MAX_APK:
  return false
 if not Release.stable_tag(tag):
  if not tag.is_empty() and tag != "android-v%d" % version:
   return false
  tag = "android-v%d" % version
 var expected := "https://github.com/%s/%s/releases/download/%s/EDILAS.apk" % [owner,repo,tag]
 return url == expected and _valid_digest(digest)

static func _valid_digest(digest: String) -> bool:
 if digest.length() != 64:
  return false
 var pattern := RegEx.new()
 pattern.compile("^[0-9a-f]{64}$")
 return pattern.search(digest) != null

static func allowed_redirect(url: String) -> bool:
 var pattern := RegEx.new()
 pattern.compile("^https://(github\\.com|release-assets\\.githubusercontent\\.com|objects\\.githubusercontent\\.com)/[^\\s#]*$")
 return pattern.search(url) != null

func _ready() -> void:
 _http = HTTPRequest.new()
 _http.timeout = 0.0
 _http.max_redirects = 0
 _http.accept_gzip = false
 _http.keep_partial_download = false
 add_child(_http)
 _http.request_completed.connect(_finished)
 set_process(false)

func _process(_delta: float) -> void:
 if not _busy:
  return
 var now := Time.get_ticks_msec()
 var received := _http.get_downloaded_bytes()
 if received > _received:
  _received = received
  _last_progress_ms = now
 elif now - _last_progress_ms >= IDLE_TIMEOUT_MS:
  cancel()
  finished.emit({"state":"error","message":"No update data arrived for 30 seconds. Check your connection and retry."})

func busy() -> bool:
 return _busy

func progress_percent() -> int:
 # Integrity verification still has to pass after the last byte arrives.
 if not _busy or _size <= 0:
  return 0
 return clampi(floori(100.0 * _received / _size),0,99)

func find_verified(size: int, digest: String) -> String:
 # A retry can reuse a previous process's staging file only after matching
 # the exact bytes against the current, validated release metadata.
 if _busy or size < 1 or size > Release.MAX_APK or not _valid_digest(digest):
  return ""
 var directory := DirAccess.open("user://updates")
 if directory == null:
  return ""
 for path: String in retained_paths():
  if not Installer.allowed_path(path) or directory.is_link(path.get_file()):
   continue
  var file := FileAccess.open(path,FileAccess.READ)
  if file == null:
   continue
  var length := file.get_length()
  file.close()
  if length == size and FileAccess.get_sha256(path) == digest:
   return path
 return ""

static func owned_file(name: String) -> bool:
 var pattern := RegEx.new()
 pattern.compile("^stage-[0-9a-f]{32}\\.apk$")
 return pattern.search(name) != null

static func retained_paths() -> Array[String]:
 var result: Array[String] = []
 var directory := DirAccess.open("user://updates")
 if directory == null:
  return result
 directory.list_dir_begin()
 var name := directory.get_next()
 while not name.is_empty():
  if not directory.current_is_dir() and owned_file(name):
   result.append("user://updates/" + name)
  name = directory.get_next()
 directory.list_dir_end()
 result.sort()
 return result

static func pending_count() -> int:
 var directory := DirAccess.open("user://updates")
 if directory == null:
  return 0
 var count := 0
 directory.list_dir_begin()
 var name := directory.get_next()
 while not name.is_empty():
  if not directory.current_is_dir() and owned_file(name):
   count += 1
  name = directory.get_next()
 directory.list_dir_end()
 return count

func discard_retained(path: String, installer_pending: bool) -> bool:
 # Caller may only invoke after explicit user action and after installer handoff ends.
 if _busy or installer_pending or path != "user://updates/" + path.get_file() or not owned_file(path.get_file()):
  return false
 if not FileAccess.file_exists(path):
  return false
 return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK

func begin(owner: String, repo: String, version: int, url: String, size: int, digest: String, tag: String = "") -> Dictionary:
 if _busy:
  return {"state":"error","message":"An update download is already in progress."}
 if not valid_request(owner,repo,version,url,size,digest,tag):
  return {"state":"error","message":"The release download details are invalid."}
 if not is_instance_valid(_http):
  return {"state":"error","message":"Update downloader is not ready."}
 if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://updates")) != OK:
  return {"state":"error","message":"Could not prepare private update storage."}
 if pending_count() >= 2:
  return {"state":"error","message":"Two update files are already retained. Review app update storage before downloading more."}
 _stage = "user://updates/stage-" + Crypto.new().generate_random_bytes(16).hex_encode() + ".apk"
 if FileAccess.file_exists(_stage):
  _stage = ""
  return {"state":"error","message":"Could not create a unique update file."}
 _size = size
 _digest = digest
 _redirects = 0
 _busy = true
 var err := _request(url)
 if err != OK:
  _busy = false
  _cleanup()
  return {"state":"error","message":"Could not start download (%d)." % err}
 return {"state":"downloading","message":"Downloading the Android update…"}

func _request(url: String) -> Error:
 _http.download_file = _stage
 _http.body_size_limit = _size
 var error := _http.request(url,PackedStringArray(["Accept: application/octet-stream"]))
 if error == OK:
  _received = 0
  _last_progress_ms = Time.get_ticks_msec()
  set_process(true)
 return error

func cancel() -> void:
 if _busy:
  set_process(false)
  _http.cancel_request()
  _busy = false
  _cleanup()

func _cleanup() -> void:
 if not _stage.is_empty() and _stage.begins_with("user://updates/stage-"):
  DirAccess.remove_absolute(ProjectSettings.globalize_path(_stage))
 _stage = ""

func _finished(result: int, status: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
 if not _busy:
  return
 if result in [HTTPRequest.RESULT_SUCCESS, HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED] and status in [301,302,303,307,308] and _redirects < MAX_REDIRECTS:
  var location := ""
  for h: String in headers:
   if h.to_lower().begins_with("location:"):
    location = h.substr(9).strip_edges()
    break
  if allowed_redirect(location):
   _redirects += 1
   if _request(location) == OK:
    return
 _busy = false
 set_process(false)
 if result != HTTPRequest.RESULT_SUCCESS or status != 200:
  _cleanup()
  finished.emit({"state":"error","message":"Update download failed (result %d, HTTP %d)." % [result,status]})
  return
 var file := FileAccess.open(_stage,FileAccess.READ)
 if file == null:
  _cleanup()
  finished.emit({"state":"error","message":"Downloaded update cannot be opened."})
  return
 var length := file.get_length()
 file.close()
 if length != _size or FileAccess.get_sha256(_stage) != _digest:
  _cleanup()
  finished.emit({"state":"error","message":"Downloaded update failed size or integrity verification."})
  return
 # Keep the uniquely named file immutable through installer handoff.
 var ready_path := _stage
 _stage = ""
 finished.emit({"state":"ready","message":"Download integrity checked against the configured release. Android must confirm installation.","path":ready_path})
