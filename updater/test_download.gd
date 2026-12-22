extends SceneTree
const Download = preload("res://updater/download.gd")
var failures := 0
var checks := 0
func check(ok: bool, label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL ", label)
func _initialize() -> void:
 var good := "https://github.com/Owner/Edilas/releases/download/android-v8/EDILAS.apk"
 var hash := "a".repeat(64)
 check(Download.valid_request("Owner","Edilas",8,good,100,hash),"valid release")
 check(not Download.valid_request("Owner","Edilas",8,good,0,hash),"zero size rejected")
 check(not Download.valid_request("Owner","Edilas",8,good,268435457,hash),"oversize rejected")
 check(not Download.valid_request("Owner","Edilas",8,good,100,"f".repeat(63)),"short digest rejected")
 check(not Download.valid_request("Owner","Edilas",8,good,100,"G".repeat(64)),"invalid digest rejected")
 check(not Download.valid_request("Owner","Edilas",9,good,100,hash),"wrong version rejected")
 check(not Download.valid_request("Owner","Other",8,good,100,hash),"wrong repo rejected")
 check(not Download.valid_request("Owner","Edilas",8,good+"?other",100,hash),"query rejected")
 check(Download.allowed_redirect("https://release-assets.githubusercontent.com/x?sig=1"),"github asset redirect")
 check(not Download.allowed_redirect("https://release-assets.githubusercontent.com.evil.test/x"),"host suffix rejected")
 check(not Download.allowed_redirect("http://github.com/x"),"cleartext rejected")
 check(not Download.allowed_redirect("https://github.com@evil.test/x"),"userinfo rejected")
 check(Download.owned_file("stage-" + "a".repeat(32) + ".apk"),"owned file detected")
 check(not Download.owned_file("stage-../other.apk"),"foreign filename rejected")
 print("Download validation ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
