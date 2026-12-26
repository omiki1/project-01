class_name SaveFile
extends RefCounted

## Shared atomic-save helpers for JSON/CFG persistence under user://.
## Writes go to "<path>.tmp" first, the previous file is moved to "<path>.bak"
## (Windows cannot rename over an existing file), the temp file is renamed into
## place, and the backup is removed on success or restored on failure. Corrupt
## files are quarantined to "<path>.corrupt" instead of silently overwritten so
## the only copy is preserved for recovery. Consumers preload this script by
## path (SaveFileHelper) so a stale global class cache cannot break saves.

const TMP_SUFFIX := ".tmp"
const BAK_SUFFIX := ".bak"
const CORRUPT_SUFFIX := ".corrupt"


static func write_text_atomic(path: String, text: String) -> Error:
	var dir_abs := ProjectSettings.globalize_path(path).get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_abs):
		if DirAccess.make_dir_recursive_absolute(dir_abs) != OK:
			push_warning("SaveFile: cannot create save directory %s for %s" % [dir_abs, path])
			return ERR_CANT_CREATE
	var tmp_path := path + TMP_SUFFIX
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveFile: cannot open temp file %s (%s)" % [tmp_path, error_string(FileAccess.get_open_error())])
		return ERR_CANT_OPEN
	var stored_ok := file.store_string(text)
	file.close()
	if not stored_ok:
		push_warning("SaveFile: failed writing temp file %s" % tmp_path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return ERR_FILE_CANT_WRITE
	return replace_file(tmp_path, path)


## Moves tmp_path onto final_path, parking any existing final file as .bak
## during the swap and restoring it if the rename fails. Returns OK on success.
static func replace_file(tmp_path: String, final_path: String) -> Error:
	var tmp_abs := ProjectSettings.globalize_path(tmp_path)
	var final_abs := ProjectSettings.globalize_path(final_path)
	var bak_path := final_path + BAK_SUFFIX
	var bak_abs := ProjectSettings.globalize_path(bak_path)
	var have_bak := false
	if FileAccess.file_exists(final_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_abs)
		var park_err := DirAccess.rename_absolute(final_abs, bak_abs)
		if park_err != OK:
			push_warning("SaveFile: cannot park existing file %s (%s)" % [final_path, error_string(park_err)])
			return park_err
		have_bak = true
	var err := DirAccess.rename_absolute(tmp_abs, final_abs)
	if err != OK:
		push_warning("SaveFile: cannot replace %s with %s (%s)" % [final_path, tmp_path, error_string(err)])
		if have_bak:
			var rollback_err := DirAccess.rename_absolute(bak_abs, final_abs)
			if rollback_err != OK:
				push_warning("SaveFile: rollback failed; previous save preserved at %s (%s)" % [bak_path, error_string(rollback_err)])
		return err
	if have_bak:
		var remove_err := DirAccess.remove_absolute(bak_abs)
		if remove_err != OK:
			push_warning("SaveFile: saved %s but could not remove backup %s (%s)" % [final_path, bak_path, error_string(remove_err)])
	return OK


## Moves an unreadable/incompatible file aside to "<path>.corrupt" so the next
## save never destroys the only copy. Returns true when a file was quarantined.
static func isolate_corrupt(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var corrupt_path := path + CORRUPT_SUFFIX
	var corrupt_abs := ProjectSettings.globalize_path(corrupt_path)
	if FileAccess.file_exists(corrupt_path):
		DirAccess.remove_absolute(corrupt_abs)
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(path), corrupt_abs)
	if err != OK:
		push_warning("SaveFile: failed to quarantine unreadable file %s (%s); original left in place" % [path, error_string(err)])
		return false
	push_warning("SaveFile: quarantined unreadable save file %s -> %s" % [path, corrupt_path])
	return true


## Reads a JSON dictionary from path. Missing files return {}. Unparseable or
## non-dictionary content is quarantined via isolate_corrupt and returns {}.
static func load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SaveFile: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("SaveFile: %s does not contain a JSON dictionary" % path)
		isolate_corrupt(path)
		return {}
	return parsed as Dictionary
