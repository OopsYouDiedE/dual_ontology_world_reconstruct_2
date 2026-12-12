extends Node3D
## Headless / interactive test harness for NewspaperPickup + NewspaperReaderOverlay.

const NewspaperReaderOverlayScript = preload("res://framework/ui/NewspaperReaderOverlay.gd")

@onready var pickup: Node3D = $NewspaperPickup
var reader: CanvasLayer


func _ready() -> void:
	reader = NewspaperReaderOverlayScript.new()
	add_child(reader)
	var issue: NewspaperIssueData = pickup.call("get_issue")
	assert(issue != null and issue.validate(), "NewspaperPickup issue must be valid")
	var ok: bool = bool(reader.call("open_issue", issue, true))
	assert(ok and bool(reader.call("is_open")), "NewspaperReaderOverlay must open issue")
	reader.call("next_page")
	assert(int(reader.call("get_current_page")) == 1, "NewspaperReaderOverlay must advance to page 1")
	reader.call("prev_page")
	assert(int(reader.call("get_current_page")) == 0, "NewspaperReaderOverlay must return to page 0")
	reader.call("close_reader")
	assert(not bool(reader.call("is_open")), "NewspaperReaderOverlay must close cleanly")
	if DisplayServer.get_name() == "headless":
		print("NEWSPAPER_TEST_PASSED")
		get_tree().quit(0)
