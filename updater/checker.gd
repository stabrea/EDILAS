extends Node
## Explicit check only. No APK is fetched or installed by this node.
const Release = preload("res://updater/release.gd")
signal completed(result: Dictionary)
var _http: HTTPRequest
var _owner := ""
var _repo := ""
var _version := 0
var _mac_version := ""
var _busy := false

func _ready() -> void:
 _http = HTTPRequest.new()
 _http.timeout = 15.0
 _http.body_size_limit = Release.MAX_METADATA
 _http.max_redirects = 0
 add_child(_http)
 _http.request_completed.connect(_finished)

func checking() -> bool:
 return _busy

func cancel() -> void:
 if _busy:
  _http.cancel_request()
  _busy = false

func check(owner: String, repo: String, installed_code: int) -> Dictionary:
 return _start(owner,repo,installed_code,"")

func check_mac(owner: String, repo: String, installed: String) -> Dictionary:
 if owner + "/" + repo != Release.MAC_REPO or Release.version_parts(installed).is_empty():
  return {"state":"error","message":"The Mac release source or installed version is invalid."}
 return _start(owner,repo,0,installed)

func _start(owner: String, repo: String, installed_code: int, mac_version: String) -> Dictionary:
 if _busy:
  return {"state":"error","message":"A release check is already running."}
 if owner.is_empty() or repo.is_empty():
  return {"state":"unconfigured","message":"No official release source is configured."}
 var url: String = Release.endpoint(owner,repo)
 if url.is_empty() or (mac_version.is_empty() and (installed_code < 1 or installed_code > Release.MAX_VERSION)):
  return {"state":"error","message":"Release configuration or installed version is invalid."}
 if not is_instance_valid(_http):
  return {"state":"error","message":"Update checker is not ready."}
 _owner = owner
 _repo = repo
 _version = installed_code
 _mac_version = mac_version
 var error := _request(url)
 if error != OK:
  return {"state":"error","message":"Could not start the release check (%d)." % error}
 _busy = true
 return {"state":"checking","message":"Checking for a new release…"}

func _request(url: String) -> Error:
 return _http.request(url,PackedStringArray(["User-Agent: EDILAS","Accept: application/vnd.github+json","Cache-Control: no-cache","X-GitHub-Api-Version: 2022-11-28"]))

func _finished(result: int, response: int, headers: PackedStringArray, body: PackedByteArray) -> void:
 if not _busy:
  return
 _busy = false
 if result != HTTPRequest.RESULT_SUCCESS:
  completed.emit({"state":"error","message":"Update check failed. Reconnect and try again."})
 elif response == 429 or (response == 403 and _rate_limited(headers)):
  completed.emit({"state":"error","message":"Too many update checks. Try again later."})
 elif response != 200:
  completed.emit({"state":"error","message":"Release source returned HTTP %d." % response})
 elif not _mac_version.is_empty():
  completed.emit(Release.inspect_mac(_mac_version,body))
 else:
  completed.emit(Release.inspect_release(_owner,_repo,_version,body))

static func _rate_limited(headers: PackedStringArray) -> bool:
 for header: String in headers:
  var name := header.get_slice(":",0).strip_edges().to_lower()
  if name == "retry-after" or (name == "x-ratelimit-remaining" and header.get_slice(":",1).strip_edges() == "0"):
   return true
 return false
