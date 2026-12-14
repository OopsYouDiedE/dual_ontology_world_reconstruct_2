extends SceneTree
## Run after python -X utf8 tools/press/typeset.py

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var reader := NewspaperReaderOverlay.new()
	root.add_child(reader)
	var count := 0
	for file in DirAccess.get_files_at("res://artifacts/press"):
		if not file.ends_with(".json"):
			continue
		var issue := NewspaperCatalog.get_issue(file.get_basename())
		if issue == null or not issue.validate():
			push_error(file)
			quit(1)
			return
		count += 1
	if count != 761 or not reader.open_issue_by_id("NP-20@1922-04-19"):
		push_error("Expected 761 generated issues and the spring draft selection")
		quit(1)
		return
	var tables := 0
	for index in reader.get_current_issue().get_page_count():
		if reader.get_current_page() != index:
			quit(1)
			return
		tables += reader._content_box.find_children("*", "GridContainer", true, false).size()
		reader.next_page()
		await process_frame
	reader.close_reader()
	print("Validated %d selections, %d tables in NP-20" % [count, tables])
	quit(0 if tables == 2 else 1)
