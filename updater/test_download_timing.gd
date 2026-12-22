extends SceneTree

class LocalDownload extends "res://updater/download.gd":
 var route := "/paced"
 func _request(_url: String) -> Error:
  return super._request(OS.get_environment("EDILAS_FIXTURE_URL") + route)

var failures := 0

func expect(ok: bool, label: String) -> void:
 if not ok:
  failures += 1
  printerr("FAIL ",label)

func start(download: LocalDownload, size: int, digest: String) -> String:
 var result := download.begin("fixture","game",11,"https://github.com/fixture/game/releases/download/android-v11/EDILAS.apk",size,digest)
 expect(result.state == "downloading","request starts")
 return download._stage

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 if not ProjectSettings.globalize_path("user://").contains("EDILAS_QA_checks-") or not OS.get_environment("EDILAS_FIXTURE_URL").begins_with("http://127.0.0.1:"):
  quit(1)
  return
 var download := LocalDownload.new()
 root.add_child(download)
 var size := 126 * 4096
 var path := start(download,size,"x".repeat(size).sha256_text())
 var began := Time.get_ticks_msec()
 var result: Dictionary = await download.finished
 var elapsed := Time.get_ticks_msec() - began
 expect(elapsed > 120_000 and result.state == "ready","active transfer survives former deadline")
 expect(download.discard_retained(path,false),"verified file retained until explicit cleanup")
 print("Paced transfer ",elapsed," ms; bytes ",size,"; outcome ",result.state)

 download.route = "/stall"
 path = start(download,size,"a".repeat(64))
 began = Time.get_ticks_msec()
 result = await download.finished
 elapsed = Time.get_ticks_msec() - began
 expect(result.state == "error" and result.message.contains("30 seconds") and elapsed >= 30_000 and elapsed < 36_000,"inactivity timeout")
 expect(not FileAccess.file_exists(path) and not download.busy(),"stalled partial removed")
 print("Stalled transfer ",elapsed," ms; outcome ",result.state)

 path = start(download,size,"a".repeat(64))
 began = Time.get_ticks_msec()
 while download._http.get_downloaded_bytes() <= 0 and Time.get_ticks_msec() - began < 5000:
  await process_frame
 expect(download._http.get_downloaded_bytes() > 0 and FileAccess.file_exists(path),"partial exists before cancel")
 download.cancel()
 expect(not FileAccess.file_exists(path) and not download.busy(),"cancel removes partial")
 download.route = "/ok"
 path = start(download,5,"hello".sha256_text())
 result = await download.finished
 expect(result.state == "ready" and download.discard_retained(path,false),"retry after cancel")
 print("Download timing failures ",failures)
 quit(1 if failures else 0)
