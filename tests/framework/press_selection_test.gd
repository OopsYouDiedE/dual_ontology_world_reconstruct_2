extends SceneTree
## Run after python -X utf8 tools/press/typeset.py

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var desk := preload("res://levels/sandbox/test_print_inspection/test_print_inspection.gd").new()
	root.add_child(desk)
	var reader := desk._reader
	desk._filter("")
	if desk._results.item_count != 761 + NewspaperCatalog.list_issue_ids().size():
		push_error("Incomplete Godot catalog")
		quit(1)
		return
	desk._filter("np-20@1922-04-19")
	if desk._results.item_count != 1:
		quit(1)
		return
	desk._open_result(0)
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
	if count != 761 or not reader.is_open() or reader.get_current_issue().issue_id != "NP-20@1922-04-19":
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
