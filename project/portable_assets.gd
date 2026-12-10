extends RefCounted
# Preserve original source bytes in editorless previews and packaged exports.
static func bytes(path: String) -> PackedByteArray:
    if FileAccess.file_exists(path):
        return FileAccess.get_file_as_bytes(path)
    if path.begins_with("res://"):
        var packed_path: String = "res://portable_raw/" + path.trim_prefix("res://") + ".bin"
        if FileAccess.file_exists(packed_path):
            return FileAccess.get_file_as_bytes(packed_path)
    return PackedByteArray()

static func png(path: String) -> Image:
    var result := Image.new()
    var data := bytes(path)
    if not data.is_empty():
        result.load_png_from_buffer(data)
    return result
