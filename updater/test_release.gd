extends SceneTree
const Release = preload("res://updater/release.gd")
var failures := 0
var checks := 0
func check(v: bool, s: String) -> void:
 checks += 1
 if not v:
  failures += 1
  printerr("FAIL ", s)
func encoded(d: Dictionary) -> PackedByteArray:
 return JSON.stringify(d).to_utf8_buffer()
func _initialize() -> void:
 var owner := "FixtureOwner"
 var repo := "EDILAS"
 var data := {"draft":false,"prerelease":false,"tag_name":"android-v8","assets":[{"name":"EDILAS.apk","size":123456,"digest":"sha256:" + "a".repeat(64),"browser_download_url":"https://github.com/FixtureOwner/EDILAS/releases/download/android-v8/EDILAS.apk"}]}
 check(not Release.validate_repo("",repo),"empty owner rejected")
 check(not Release.validate_repo("../bad",repo),"path rejected")
 check(Release.validate_repo(owner,repo),"valid repo")
 check(Release.endpoint(owner,repo)=="https://api.github.com/repos/FixtureOwner/EDILAS/releases/latest","endpoint")
 check(Release.inspect_release("",repo,7,encoded(data)).state=="unconfigured","unconfigured")
 check(Release.inspect_release(owner,repo,7,encoded(data)).state=="available","upgrade")
 check(Release.inspect_release(owner,repo,8,encoded(data)).state=="current","same version")
 check(Release.inspect_release(owner,repo,9,encoded(data)).state=="current","older version")
 for key: String in ["draft","prerelease"]:
  for invalid: Variant in [true, null, 0, "false"]:
   var d := data.duplicate(true)
   d[key] = invalid
   check(Release.inspect_release(owner,repo,7,encoded(d)).state=="error",key)
 for tag: String in ["v8","android-v0","android-v08","android-v8/../x","android-v2147483648"]:
  var d := data.duplicate(true)
  d.tag_name = tag
  check(Release.inspect_release(owner,repo,7,encoded(d)).state=="error","bad tag "+tag)
 for url: String in ["http://github.com/FixtureOwner/EDILAS/releases/download/android-v8/EDILAS.apk","https://evil.test/EDILAS.apk","https://github.com/other/EDILAS/releases/download/android-v8/EDILAS.apk","https://github.com/FixtureOwner/EDILAS/releases/download/android-v8/EDILAS.apk?x=1"]:
  var d := data.duplicate(true)
  d.assets[0].browser_download_url = url
  check(Release.inspect_release(owner,repo,7,encoded(d)).state=="error","bad url")
 for digest: Variant in [null, "sha256:" + "A".repeat(64), "sha256:abcd", "md5:" + "a".repeat(64), "sha256:" + "g".repeat(64)]:
  var d := data.duplicate(true)
  d.assets[0].digest = digest
  check(Release.inspect_release(owner,repo,7,encoded(d)).state=="error","bad digest")
 for invalid_name: Variant in [null, 1, false, [], {}]:
  var d := data.duplicate(true)
  d.assets[0].name = invalid_name
  check(Release.inspect_release(owner,repo,7,encoded(d)).state=="error","bad asset name")
 var duplicate := data.duplicate(true)
 duplicate.assets.append(duplicate.assets[0].duplicate(true))
 check(Release.inspect_release(owner,repo,7,encoded(duplicate)).state=="error","duplicate")
 var huge := PackedByteArray(); huge.resize(Release.MAX_METADATA + 1)
 check(Release.inspect_release(owner,repo,7,huge).state=="error","too large")
 check(Release.inspect_release(owner,repo,7,"{".to_utf8_buffer()).state=="error","invalid json")
 print("Release checks ",checks," failures ",failures)
 quit(0 if failures == 0 else 1)
