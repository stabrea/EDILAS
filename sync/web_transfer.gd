extends RefCounted
## Browser file picker and download adapter. Does not access player archives.
## Call from a user gesture. The caller validates bytes before creating a branch.
const Archive = preload("res://core/archive.gd")
signal selected(bytes: PackedByteArray)
signal failed(reason: String)
signal cancelled
var _callback: JavaScriptObject
var _picker: JavaScriptObject
var _busy := false

func pick() -> bool:
	if not OS.has_feature("web"):
		failed.emit("Browser file selection is only available in a Web build.")
		return false
	if _busy:
		failed.emit("A file selection is already open.")
		return false
	_callback = JavaScriptBridge.create_callback(_receive)
	_busy = true
	JavaScriptBridge.eval("""globalThis.__edilasChooseRecord = function(done, limit) {
  const input = document.createElement('input');
  input.type = 'file'; input.accept = '.edilas,application/octet-stream';
  input.style.display = 'none'; document.body.appendChild(input);
  let finished = false;
  const finish = (kind, value) => {
    if (finished) return; finished = true; input.remove(); done(kind, value);
  };
  input.addEventListener('cancel', () => finish('cancel', null), {once:true});
  input.addEventListener('change', () => {
    const file = input.files && input.files[0];
    if (!file) { finish('cancel', null); return; }
    if (!Number.isFinite(file.size) || file.size < 1 || file.size > limit) {
      finish('error', 'The selected file is empty or too large.'); return;
    }
    const reader = new FileReader();
    reader.onload = () => finish('selected', new Uint8Array(reader.result));
    reader.onerror = () => finish('error', 'The selected file could not be read.');
    reader.onabort = () => finish('cancel', null);
    try { reader.readAsArrayBuffer(file); } catch (_) { finish('error', 'The selected file could not be read.'); }
  }, {once:true});
  try { input.click(); } catch (_) { finish('error', 'The browser could not open its file picker.'); }
  return { cancel: () => finish('cancel', null) };
};""", true)
	var window := JavaScriptBridge.get_interface("window")
	if window == null:
		_busy = false
		_callback = null
		failed.emit("The browser file picker is unavailable.")
		return false
	_picker = window.call("__edilasChooseRecord", _callback, Archive.LIMIT)
	if _picker == null and _busy:
		_busy = false
		_callback = null
		failed.emit("The browser file picker could not start.")
		return false
	return true

func cancel_pending() -> void:
	# Provides an explicit reset when an older browser omits its cancel event.
	if _busy and _picker != null:
		_picker.call("cancel")

func _receive(args: Array) -> void:
	if not _busy:
		return
	_busy = false
	var kind := str(args[0]) if args.size() > 0 else "error"
	if kind == "selected" and args.size() > 1 and args[1] is JavaScriptObject:
		var data: PackedByteArray = JavaScriptBridge.js_buffer_to_packed_byte_array(args[1])
		if data.size() > 0 and data.size() <= Archive.LIMIT:
			selected.emit(data)
		else:
			failed.emit("The selected file is empty or too large.")
	elif kind == "cancel":
		cancelled.emit()
	else:
		failed.emit(str(args[1]) if args.size() > 1 else "The selected file could not be read.")
	call_deferred("_release_callback")

func _release_callback() -> void:
	if not _busy:
		_callback = null
		_picker = null

func download(bytes: PackedByteArray) -> bool:
	if not OS.has_feature("web"):
		failed.emit("Browser download is only available in a Web build.")
		return false
	if bytes.is_empty() or bytes.size() > Archive.LIMIT:
		failed.emit("The record is empty or too large to download.")
		return false
	JavaScriptBridge.download_buffer(bytes, "pilgrimage.edilas", "application/octet-stream")
	return true
