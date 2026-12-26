extends RefCounted
## Public release metadata validation. This does not authenticate an APK or install it.
const MAX_METADATA := 1048576
const MAX_APK := 268435456
const MAX_VERSION := 2100000000
const ASSET := "EDILAS.apk"
const MAC_ASSET := "EDILAS-macOS.zip"
const MAC_REPO := "stabrea/EDILAS"

static func _answer(state: String, message: String, version: int = 0, url: String = "", bytes: int = 0) -> Dictionary:
 return {"state":state,"message":message,"version":version,"asset_url":url,"asset_size":bytes}

static func validate_repo(owner: String, repo: String) -> bool:
 if owner.is_empty() or owner.length() > 39 or repo.is_empty() or repo.length() > 100:
  return false
 if owner.begins_with("-") or owner.ends_with("-") or owner.contains("--") or repo in [".",".."]:
  return false
 var owner_re := RegEx.new()
 owner_re.compile("^[A-Za-z0-9-]+$")
 var repo_re := RegEx.new()
 repo_re.compile("^[A-Za-z0-9_.-]+$")
 return owner_re.search(owner) != null and repo_re.search(repo) != null

static func endpoint(owner: String, repo: String) -> String:
 return "https://api.github.com/repos/%s/%s/releases/latest" % [owner,repo] if validate_repo(owner,repo) else ""

static func version_parts(version: String) -> PackedInt32Array:
 var fields := version.split(".")
 if fields.size() != 3:
  return PackedInt32Array()
 var numbers := PackedInt32Array()
 for field: String in fields:
  if field.length() > 9 or not field.is_valid_int() or int(field) < 0 or str(int(field)) != field:
   return PackedInt32Array()
  numbers.append(int(field))
 return numbers

static func stable_tag(tag: String) -> bool:
 return tag.begins_with("v") and not version_parts(tag.substr(1)).is_empty()

static func mac_page(tag: String, installed: String) -> String:
 var current := version_parts(installed)
 if not stable_tag(tag) or current.is_empty():
  return ""
 var latest := version_parts(tag.substr(1))
 for index in 3:
  if latest[index] > current[index]:
   return "https://github.com/" + MAC_REPO + "/releases/tag/" + tag
  if latest[index] < current[index]:
   break
 return ""

static func _metadata(body: PackedByteArray, filename: String) -> Dictionary:
 if body.is_empty() or body.size() > MAX_METADATA:
  return _answer("error","Release response is empty or too large.")
 var json := JSON.new()
 if json.parse(body.get_string_from_utf8()) != OK:
  return _answer("error","Release response is not valid JSON.")
 var parsed: Variant = json.data
 if parsed is not Dictionary:
  return _answer("error","Release response is invalid.")
 if typeof(parsed.get("draft")) != TYPE_BOOL or typeof(parsed.get("prerelease")) != TYPE_BOOL:
  return _answer("error","Release status is invalid.")
 if parsed.draft or parsed.prerelease:
  return _answer("error","Release is not stable.")
 var tag: Variant = parsed.get("tag_name")
 if tag is not String:
  return _answer("error","Release tag is missing.")
 var assets: Variant = parsed.get("assets")
 if assets is not Array or assets.size() > 100:
  return _answer("error","Release asset list is invalid.")
 var found: Array = []
 for asset: Variant in assets:
  if asset is Dictionary and asset.get("name") is String and asset.name == filename:
   found.append(asset)
 if found.size() != 1:
  return _answer("error","The latest release must include exactly one " + filename + ".")
 var a: Dictionary = found[0]
 var size: Variant = a.get("size")
 if typeof(size) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(size)) or float(size) != floorf(float(size)) or float(size) < 1 or float(size) > MAX_APK:
  return _answer("error","Download size is invalid or exceeds the limit.")
 return {"tag":tag,"asset":a,"page":parsed.get("html_url")}

static func inspect_mac(installed: String, body: PackedByteArray) -> Dictionary:
 var metadata := _metadata(body,MAC_ASSET)
 if metadata.has("state"):
  return metadata
 var tag: String = metadata.tag
 if not stable_tag(tag) or version_parts(installed).is_empty():
  return _answer("error","Mac release version is invalid.")
 var asset: Dictionary = metadata.asset
 var base := "https://github.com/" + MAC_REPO + "/releases/"
 if metadata.page is not String or metadata.page != base + "tag/" + tag:
  return _answer("error","GitHub release page does not match this version.")
 if asset.get("state") is not String or asset.state != "uploaded":
  return _answer("error","The Mac download is unavailable.")
 if asset.get("browser_download_url") is not String or asset.browser_download_url != base + "download/" + tag + "/" + MAC_ASSET:
  return _answer("error","Unexpected Mac download address.")
 if mac_page(tag,installed).is_empty():
  return _answer("current","No newer Mac release is available.")
 return {"state":"available","message":"EDILAS " + tag + " is available for Mac.","mac_tag":tag}

static func inspect_release(owner: String, repo: String, installed_code: int, body: PackedByteArray) -> Dictionary:
 if owner.is_empty() or repo.is_empty():
  return _answer("unconfigured","No official release source is configured.")
 if not validate_repo(owner,repo) or installed_code < 1 or installed_code > MAX_VERSION:
  return _answer("error","Release configuration or installed version is invalid.")
 var metadata := _metadata(body,ASSET)
 if metadata.has("state"):
  return metadata
 var tag: String = metadata.tag
 var a: Dictionary = metadata.asset
 var identifier: Variant = a.get("label") if stable_tag(tag) else tag
 if identifier is not String or not identifier.begins_with("android-v"):
  return _answer("error","The Android release needs an android-v version code.")
 var digits: String = identifier.trim_prefix("android-v")
 if digits.is_empty() or digits.length() > 10 or not digits.is_valid_int() or digits.begins_with("0"):
  return _answer("error","Release version code is invalid.")
 var version: int = int(digits)
 if version < 1 or version > MAX_VERSION or str(version) != digits:
  return _answer("error","Release version code is invalid.")
 var url: Variant = a.get("browser_download_url")
 var expected := "https://github.com/%s/%s/releases/download/%s/%s" % [owner,repo,tag,ASSET]
 if url is not String or url != expected:
  return _answer("error","APK URL does not match the configured release.")
 if a.has("state") and a.state != "uploaded":
  return _answer("error","The Android download is unavailable. Try again later.")
 # Only Android's integer build code determines upgrade order. Display the
 # published release name separately so a lagging feed cannot suggest a downgrade.
 var published := tag if stable_tag(tag) else "build %d" % version
 if version == installed_code:
  return _answer("current","You’re current. Latest Android release · " + published,version)
 if version < installed_code:
  return _answer("current","This build is newer than the public release · " + published,version)
 var digest: Variant = a.get("digest")
 var digest_re := RegEx.new()
 digest_re.compile("^sha256:[0-9a-f]{64}$")
 if digest is not String or digest_re.search(digest) == null:
  return _answer("error","Release does not include a valid APK SHA-256 digest.")
 var size_mb := maxf(0.1,float(a.size) / 1000000.0)
 var answer := _answer("available","Update available · %s · %.1f MB" % [published,size_mb],version,url,int(a.size))
 answer["tag"] = tag
 answer["sha256"] = digest.trim_prefix("sha256:")
 return answer
